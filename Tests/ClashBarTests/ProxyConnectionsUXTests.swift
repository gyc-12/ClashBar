import AppKit
import Foundation
import os
import Testing

@testable import ClashBar

/// Used only by the serialized suite below. All controller traffic goes through this URLProtocol.
private final class TestController: URLProtocol, @unchecked Sendable {
    enum Reply {
        case http(Int, Data = Data())
        case offline
        case afterTargetChange(Data, @MainActor @Sendable () -> Void)
    }

    struct State {
        var calls: [String] = []
        var replies: [String: Reply] = [
            "GET /proxies": .http(200, Data(#"{"proxies":{}}"#.utf8)),
            "GET /providers/proxies": .http(200, Data(#"{"providers":{}}"#.utf8)),
            "GET /version": .http(200, Data(#"{"version":"test"}"#.utf8)),
            "GET /configs": .http(200, Data("{}".utf8)),
        ]
    }

    static let state = OSAllocatedUnfairLock(initialState: State())
    static var calls: [String] { state.withLock { $0.calls } }

    static func reply(_ reply: Reply, to call: String) { state.withLock { $0.replies[call] = reply } }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}
    override func startLoading() {
        guard let url = request.url, let method = request.httpMethod else { return }
        let key = "\(method) \(url.path(percentEncoded: true))"
        let reply = Self.state.withLock { state in
            state.calls.append(key)
            return state.replies[key] ?? .http(method == "GET" ? 404 : 204)
        }
        switch reply {
        case .offline:
            client?.urlProtocol(self, didFailWithError: URLError(.notConnectedToInternet))
        case let .http(status, data):
            finish(url, status: status, data: data)
        case let .afterTargetChange(data, changeTarget):
            if Thread.isMainThread {
                MainActor.assumeIsolated { changeTarget() }
            } else {
                DispatchQueue.main.sync { changeTarget() }
            }
            finish(url, status: 200, data: data)
        }
    }

    private func finish(_ url: URL, status: Int, data: Data) {
        let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: "HTTP/1.1", headerFields: nil)!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: data)
        client?.urlProtocolDidFinishLoading(self)
    }
}

@Suite(.serialized)
@MainActor
struct ProxyConnectionsUXTests {
    private func environment() throws -> NativeRuleTestEnvironment {
        TestController.state.withLock { $0 = TestController.State() }
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [TestController.self]
        let session = URLSession(configuration: configuration)
        let environment = try NativeRuleTestEnvironment(coreOverride: DiagnosticsTestCore(), session: session)
        let model = environment.model
        model.controller = "127.0.0.1:1"
        model.apiClient = MihomoAPIService(controller: model.controller, secret: nil, session: session)
        model.apiStatus = .healthy
        model.activeMenuTab = .connections
        model.statusBarDisplayMode = .iconOnly
        model.trafficStatisticsEnabled = false
        return environment
    }

    private func connection(_ id: String, chains: [String] = [], host: String? = nil, process: String? = nil,
                            network: String = "tcp", upload: Int64 = 0) -> ConnectionSummary {
        ConnectionSummary(id: id, upload: upload, download: nil, start: nil, rule: nil, rulePayload: nil, chains: chains,
                          metadata: ConnectionMetadata(network: network, sourceIP: nil, destinationIP: nil, host: host, process: process))
    }

    @Test func selectorUsesCompleteLiveSnapshotAndIgnoresIndividualCloseFailures() async throws {
        let env = try environment()
        defer { env.clean() }
        let model = env.model
        let group = "组/A 100%"
        model.proxyGroups = [ProxyGroup(name: group, now: "old", all: ["old", "new"])]
        let direct = (0..<125).map { connection("direct-\($0)", chains: ["DIRECT"]) }
        model.connectionsStore.applySnapshot(direct + [
            connection("other", chains: ["old", group + "2"]), connection("no-chain"),
            connection("expired", chains: ["old", group]), connection("live", chains: ["old", "nested", group]),
        ])
        TestController.reply(.http(404), to: "DELETE /connections/expired")
        await model.switchProxy(group: group, target: "new")
        let calls = TestController.calls
        #expect(calls.first == "PUT /proxies/%E7%BB%84%2FA%20100%25")
        #expect(calls.filter { $0.hasPrefix("DELETE ") }.sorted() == ["DELETE /connections/expired", "DELETE /connections/live"])
        #expect(!calls.contains("GET /connections"))
        #expect(calls.contains("GET /proxies"))
        #expect(model.errorLogs.allSatisfy { $0.level != "error" })
    }

    @Test(arguments: [false, true])
    func selectorFetchesOneSnapshotWhenStreamIsEmptyOrStale(stale: Bool) async throws {
        let env = try environment()
        defer { env.clean() }
        let model = env.model
        model.connectionsStore.applySnapshot(stale ? [connection("stale", chains: ["Work"])] : [])
        if stale { model.cancelStream(.connections) }
        let fresh = [connection("fresh", chains: ["Work"]), connection("other", chains: ["Working"])]
        TestController.reply(.http(200, try JSONEncoder().encode(["connections": fresh])), to: "GET /connections")
        await model.switchProxy(group: "Work", target: "new")
        let calls = TestController.calls
        #expect(Array(calls.prefix(3)) == ["PUT /proxies/Work", "GET /connections", "DELETE /connections/fresh"])
        #expect(calls.filter { $0 == "GET /connections" }.count == 1)
        #expect(calls.filter { $0.hasPrefix("DELETE ") }.count == 1)
    }

    @Test func snapshotFailureLeavesSwitchSuccessfulAndDoesNotRetry() async throws {
        let env = try environment()
        defer { env.clean() }
        TestController.reply(.offline, to: "GET /connections")
        await env.model.switchProxy(group: "Work", target: "new")
        #expect(TestController.calls.filter { $0 == "GET /connections" }.count == 1)
        #expect(!TestController.calls.contains { $0.hasPrefix("DELETE ") })
        #expect(TestController.calls.contains("GET /proxies"))
        #expect(env.model.errorLogs.allSatisfy { $0.level != "error" })
    }

    @Test func targetChangeDuringSnapshotReadDiscardsPendingDisconnects() async throws {
        let env = try environment()
        defer { env.clean() }
        let model = env.model
        let previousClient = try model.clientOrThrow()
        let snapshot = try JSONEncoder().encode(["connections": [connection("same-id", chains: ["Work"])]])
        TestController.reply(.afterTargetChange(snapshot) {
            model.clearProxyPresentation()
            model.controllerSecret = "new-test-target"
            model.ensureAPIClient()
        }, to: "GET /connections")
        await model.switchProxy(group: "Work", target: "next")
        #expect(TestController.calls == ["PUT /proxies/Work", "GET /connections"])
        #expect(previousClient !== model.apiClient && previousClient.secret == nil)
    }

    @Test func throttledStreamDisconnectInvalidatesCacheAndBulkCloseVisitsEveryID() async throws {
        let env = try environment()
        defer { env.clean() }
        let model = env.model
        model.connectionsStore.applySnapshot([connection("cached", chains: ["Work"])])
        model.streamCoordinator.onDisconnect("connections", "offline", false)
        #expect(!model.connectionsStore.hasLiveSnapshot && model.errorLogs.isEmpty)
        let ids = (1...16).map { "c\($0)" }
        TestController.reply(.http(404), to: "DELETE /connections/c3")
        await model.closeConnections(ids: ids)
        #expect(TestController.calls.sorted() == ids.map { "DELETE /connections/\($0)" }.sorted())
    }

    @Test func disabledPreferenceRepeatedSelectionAndFailedSwitchSkipCleanup() async throws {
        let env = try environment()
        defer { env.clean() }
        let model = env.model
        #expect(model.autoCloseConnectionsOnSwitch)
        model.proxyGroups = [ProxyGroup(name: "Work", now: "same", all: ["same", "other"])]
        await model.switchProxy(group: "Work", target: "same")
        model.autoCloseConnectionsOnSwitch = false
        let reopened = try NativeRuleTestEnvironment(defaults: env.defaults)
        defer { reopened.clean() }
        #expect(!reopened.model.autoCloseConnectionsOnSwitch)
        await model.switchProxy(group: "Work", target: "other")
        model.autoCloseConnectionsOnSwitch = true
        TestController.reply(.http(400), to: "PUT /proxies/Work")
        await model.switchProxy(group: "Work", target: "invalid")
        #expect(TestController.calls.filter { $0 == "PUT /proxies/Work" }.count == 3)
        #expect(!TestController.calls.contains { $0.contains("/connections") })
        #expect(model.errorLogs.contains { $0.level == "error" })
    }

    @Test func modeClosesAllOnlyAfterSuccessAndKeepsModeOnCleanupFailure() async throws {
        let env = try environment()
        defer { env.clean() }
        let model = env.model
        model.currentMode = .rule
        TestController.reply(.http(503), to: "DELETE /connections")
        await model.switchMode(to: .global)
        await model.switchMode(to: .global)
        #expect(TestController.calls == ["PATCH /configs", "DELETE /connections"])
        #expect(model.currentMode == .global && model.errorLogs.allSatisfy { $0.level != "error" })
        model.autoCloseConnectionsOnSwitch = false
        await model.switchMode(to: .direct)
        #expect(model.currentMode == .direct)
        model.autoCloseConnectionsOnSwitch = true
        TestController.reply(.http(400), to: "PATCH /configs")
        await model.switchMode(to: .rule)
        #expect(model.currentMode == .direct)
        #expect(TestController.calls == ["PATCH /configs", "DELETE /connections", "PATCH /configs", "PATCH /configs"])
    }

    @Test func historyDiffsCompleteSnapshotsAndRetainsLatestSummaryAndTime() throws {
        let store = ConnectionsStore()
        let first = (0..<220).map { connection("id-\($0)") }
        store.applySnapshot(first)
        store.applySnapshot(Array(first.reversed()))
        #expect(store.connectionsCount == 220 && store.closedConnections.isEmpty)
        let latest = connection("id-219", upload: 900)
        store.applySnapshot(Array(first.dropLast()) + [latest])
        let time = Date(timeIntervalSince1970: 1000)
        store.applySnapshot([latest], at: time)
        #expect(store.closedConnections.count == 200 && store.closedConnections.allSatisfy { $0.closedAt == time })
        store.applySnapshot([], at: time.addingTimeInterval(1))
        let closed = try #require(store.closedConnections.first)
        #expect(closed.summary == latest && closed.closedAt == time.addingTimeInterval(1))
        store.applySnapshot([])
        #expect(store.closedConnections.first?.id == closed.id && store.closedConnections.count == 200)
        store.applySnapshot([latest])
        store.applySnapshot([])
        #expect(store.closedConnections[0].id != closed.id && store.closedConnections[1].id == closed.id)
    }

    @Test func clearingHistoryAndReleasingPanelRebuildTheBaseline() {
        let store = ConnectionsStore()
        let a = connection("a"), b = connection("b")
        store.applySnapshot([a, b])
        store.applySnapshot([a])
        store.clearHistory()
        #expect(store.hasLiveSnapshot && store.connections == [a] && store.closedConnections.isEmpty)
        store.applySnapshot([b])
        #expect(store.closedConnections.isEmpty)
        store.applySnapshot([a])
        let closed = store.closedConnections
        #expect(closed.map(\.summary.id) == ["b"])
        store.releaseActiveSnapshot()
        #expect(!store.hasLiveSnapshot && store.connections.isEmpty && store.closedConnections == closed)
        store.applySnapshot([b])
        #expect(store.closedConnections == closed)
    }

    @Test func configChangeCoreStopAndRemoteSwitchResetHistoryAndRejectOldTargetFrames() async throws {
        let env = try environment()
        defer { env.clean() }
        let model = env.model
        let store = model.connectionsStore
        func seed() -> UUID {
            store.applySnapshot([connection("a"), connection("b")])
            store.applySnapshot([connection("a")])
            return store.sessionID
        }
        model.syncConfigDisplayState()
        let original = seed()
        model.syncConfigDisplayState()
        #expect(store.sessionID == original && !store.closedConnections.isEmpty)
        let next = env.config.deletingLastPathComponent().appendingPathComponent("other.yaml")
        try Data("rules: ['MATCH,DIRECT']".utf8).write(to: next)
        model.configService.selectConfig(next)
        model.syncConfigDisplayState()
        #expect(store.sessionID != original && store.closedConnections.isEmpty && store.connections.isEmpty)
        let beforeStop = seed()
        await model.stopCore()
        #expect(store.sessionID != beforeStop && store.closedConnections.isEmpty && !store.hasLiveSnapshot)
        let beforeRemote = seed()
        let local = model.currentTrafficStatsTargetID
        let remote = RemoteMachine(name: "Test", host: "127.0.0.1", port: 1)
        model.remoteMachineStore.addMachine(remote)
        await model.switchToMachineTarget(.remote(remote))
        defer { model.cancelPolling() }
        #expect(model.isRemoteTarget && store.sessionID != beforeRemote && store.closedConnections.isEmpty)
        let frame = try JSONEncoder().encode(["connections": [connection("old")]])
        model.isPanelPresented = true
        model.handleConnectionsPayload(frame, targetID: local)
        #expect(store.connections.isEmpty)
        model.handleConnectionsPayload(frame, targetID: model.currentTrafficStatsTargetID)
        #expect(store.connectionsCount == 1 && store.closedConnections.isEmpty)
        model.handleConnectionsPayload(Data("{}".utf8), targetID: model.currentTrafficStatsTargetID)
        #expect(!store.hasLiveSnapshot && store.connectionsCount == 1 && store.closedConnections.isEmpty)
    }

    @Test func filteringAndSortingUseEveryMatchAndPausedActionsOnlyTargetLiveIDs() {
        let list = ConnectionsViewModel()
        let work = (0..<132).map { connection("w\($0)", host: "work.test", upload: Int64($0)) }
        let others = [connection("udp", host: "work.test", network: "udp"), connection("other", host: "else.test")]
        let all = work + others
        list.filterText = "Work"
        list.transportFilter = .tcp
        list.sortOption = .uploadDesc
        func update(_ live: [ConnectionSummary], closed: [ClosedConnectionRecord] = []) {
            list.updateVisibleConnections(from: live, closed: closed) { $0.metadata?.host ?? "" }
        }
        update(all)
        #expect(list.visibleRows.count == 120 && list.visibleRows.first?.connection.id == "w131")
        #expect(list.filteredActiveIDs == work.map(\.id))
        list.togglePause(currentConnections: all)
        update([work[130]] + others + [connection("new", host: "work.test")])
        #expect(list.filteredActiveIDs == ["w130"])

        let time = Date(timeIntervalSince1970: 100)
        let closed = [ClosedConnectionRecord(summary: work[0], closedAt: time),
                      ClosedConnectionRecord(summary: others[0], closedAt: time),
                      ClosedConnectionRecord(summary: work[1], closedAt: time.addingTimeInterval(10))]
        list.section = .closed
        list.sortOption = .newest
        update(all, closed: closed)
        #expect(list.visibleRows.map(\.connection.id) == ["w1", "w0"] && list.filteredActiveIDs.isEmpty)
        #expect(list.visibleRows.first?.closedAt == closed.last?.closedAt)
        list.sortOption = .oldest
        update(all, closed: closed)
        #expect(list.visibleRows.map(\.connection.id) == ["w0", "w1"])
    }

    @Test func rowMenuUsesExactAppAndDomainAndOffersInspectAndCopyOnHistory() throws {
        let env = try environment()
        defer { env.clean() }
        let model = env.model
        let first = connection("first", host: "Example.com", process: "Browser")
        let sameApp = connection("app", host: "sub.example.com", process: "Browser")
        let sameHost = connection("host", host: "example.COM", process: "Browser Helper")
        model.connectionsStore.applySnapshot([first, sameApp, sameHost, connection("unknown")])
        var batch: [String] = []
        func menu(_ row: ConnectionListRow) -> CompactMenu {
            CompactMenu(items: ConnectionsTabView.makeRowMenu(for: row, appViewModel: model,
                closeOne: { _ in Issue.record("Unexpected individual close") }, closeBatch: { batch = $0 }))
        }
        let active = menu(ConnectionListRow(active: first))
        let processTitle = model.tr("ui.connections.close_process"), hostTitle = model.tr("ui.connections.close_host")
        CompactMenu.performAction(for: try #require(active.menu.item(withTitle: processTitle)))
        #expect(batch == ["first", "app"])
        CompactMenu.performAction(for: try #require(active.menu.item(withTitle: hostTitle)))
        #expect(batch == ["first", "host"])
        batch = []
        model.connectionsStore.resetSession()
        CompactMenu.performAction(for: try #require(active.menu.item(withTitle: hostTitle)))
        #expect(batch.isEmpty)
        let blank = menu(ConnectionListRow(active: connection("unknown")))
        #expect(blank.menu.item(withTitle: processTitle) == nil && blank.menu.item(withTitle: hostTitle) == nil)

        let row = ConnectionListRow(closed: ClosedConnectionRecord(summary: first, closedAt: Date()))
        let history = menu(row)
        for title in [processTitle, hostTitle, model.tr("ui.action.close_connection")] {
            #expect(history.menu.item(withTitle: title) == nil)
        }
        for key in ["ui.action.copy_host", "ui.action.copy_connection_id", "ui.app_rule.for_process"] {
            #expect(history.menu.item(withTitle: model.tr(key)) != nil)
        }
        CompactMenu.performAction(for: try #require(history.menu.item(withTitle: model.tr("ui.diagnostics.connection_details"))))
        #expect(model.connectionDetailContext == row)
    }

    @Test func quickMenuShowsSixEligibleSelectorsInOrderAndReflectsProxyPorts() async throws {
        let env = try environment()
        defer { env.clean() }
        let model = env.model
        let longName = String(repeating: "节点", count: 20)
        let regular = (0..<7).map { ProxyGroup(name: "Group \($0)", type: "Selector", now: nil, all: ["A"]) }
        model.proxyGroups = [ProxyGroup(name: "hidden", type: "Selector", all: ["A"], hidden: true),
                             ProxyGroup(name: "auto", type: "URLTest", all: ["A"]),
                             ProxyGroup(name: "empty", type: "Selector", all: []),
                             ProxyGroup(name: "Work", type: "Selector", now: longName, all: [longName, "B"])] + regular
        func menu() -> CompactMenu { CompactMenu(items: StatusItemController.makeQuickMenuItems(appViewModel: model) {}) }
        let copy = model.tr("ui.quick.copy_terminal")
        model.mixedPort = 0
        model.port = nil
        model.socksPort = nil
        let disabled = menu()
        #expect(disabled.menu.item(withTitle: copy)?.isEnabled == false)
        model.socksPort = 1080
        let enabled = menu()
        #expect(enabled.menu.item(withTitle: copy)?.isEnabled == true)
        let groups = enabled.menu.items.filter { $0.submenu != nil }
        #expect(groups.count == 6)
        #expect(groups.dropFirst().map(\.title) == (0..<5).map { "Group \($0)" })
        let first = try #require(groups.first)
        #expect(first.title.hasPrefix("Work · ") && first.title.hasSuffix("…"))
        #expect(first.submenu?.items.map(\.title) == [longName, "B"])
        #expect(first.submenu?.items.map(\.state) == [.on, .off])
        let selected = try #require(first.submenu?.item(withTitle: longName))
        CompactMenu.performAction(for: selected)
        let success = model.tr("log.action.success", model.tr("log.action_name.switch_proxy", "Work", longName))
        let timeout = ContinuousClock.now.advanced(by: .seconds(3))
        while model.errorLogs.first?.message != success, ContinuousClock.now < timeout {
            try await Task.sleep(for: .milliseconds(10))
        }
        #expect(model.errorLogs.first?.message == success && TestController.calls.first == "PUT /proxies/Work")
    }

    @Test func nodeFiltersCombineProtocolSearchAvailabilityAndTimeoutFolding() {
        let nodes = ["untested", "timed-out", "zero", "negative", "measured", "late-unknown", "positive"]
        let types = ["untested": "Shadowsocks", "timed-out": "ss", "zero": "Trojan", "negative": "Trojan",
                     "measured": "Hysteria2", "late-unknown": "SS", "positive": "hy2"]
        func evaluate(_ filter: ProxyNodeFilter, _ delays: [String: Int], nodes names: [String]? = nil) -> ProxyNodeFilter.Result {
            filter.evaluate(names ?? nodes, folded: ["timed-out"], timedOut: ["timed-out"],
                            typeForNode: { types[$0] }, delayForNode: { delays[$0] })
        }
        let all = evaluate(ProxyNodeFilter(), [:])
        #expect(all.protocols == ["SS", "Trojan", "Hysteria2"] && all.sections.folded == ["timed-out"])
        #expect(evaluate(ProxyNodeFilter(query: "timed-out"), [:]).sections.visible == ["timed-out"])
        var filter = ProxyNodeFilter(onlyAvailable: true)
        var delays = ["zero": 0, "negative": -10]
        #expect(evaluate(filter, delays).sections.visible == ["untested", "measured", "late-unknown", "positive"])
        delays["measured"] = 15
        delays["positive"] = 20
        #expect(evaluate(filter, delays).sections.visible == ["measured", "positive"])
        filter.selectedProtocol = "SS"
        #expect(evaluate(filter, delays).sections.visible.isEmpty)
        filter.query = "untested"
        #expect(evaluate(filter, delays).sections.visible.isEmpty)
        filter = ProxyNodeFilter(selectedProtocol: "Trojan")
        let single = evaluate(filter, [:], nodes: ["untested", "late-unknown"])
        #expect(single.protocols == ["SS"] && single.selectedProtocol == nil && single.sections.visible.count == 2)
        #expect(ProxyNodeFilter.protocolName("url-test") == ProxyNodeFilter.protocolName("Selector"))
        #expect(ProxyNodeFilter.protocolName("  ") == nil)
    }

    @Test func dialerUsesRuntimeThenCurrentLocalYAMLAndDropsPreviousMappings() throws {
        let env = try environment()
        defer { env.clean() }
        let model = env.model
        let yaml = Data("""
        proxies:
          - {name: leaf, type: ss, dialer-proxy: File}
          - {name: localOnly, type: ss, dialer-proxy: FileOnly}
        proxy-groups:
          - {name: Work, type: select, proxies: [leaf, localOnly], dialer-proxy: Relay}
        """.utf8)
        try yaml.write(to: env.config)
        model.refreshNativeProxyProviderDocument()
        model.rememberAppliedProviderConfig(url: env.config, data: yaml)
        let body = #"{"proxies":{"Work":{"name":"Work","all":["leaf","localOnly"],"dialer-proxy":"  "},"leaf":{"name":"leaf","dialer-proxy":"  Runtime  "}}}"#
        let runtime = try JSONDecoder().decode(ProxyGroupsResponse.self, from: Data(body.utf8))
        #expect(runtime.proxies["Work"]?.dialerProxy == nil && runtime.proxies["leaf"]?.dialerProxy == "Runtime")
        model.applyProxyGroupsResponse(runtime, proxyProviders: [:])
        #expect(model.proxyStore.proxyDialerProxies == ["leaf": "Runtime", "Work": "Relay", "localOnly": "FileOnly"])
        try Data("rules: ['MATCH,DIRECT']".utf8).write(to: env.config)
        model.refreshNativeProxyProviderDocument()
        model.applyProxyGroupsResponse(runtime, proxyProviders: [:])
        #expect(model.proxyStore.proxyDialerProxies == ["leaf": "Runtime"])
        try yaml.write(to: env.config)
        model.refreshNativeProxyProviderDocument()
        let remote = RemoteMachine(name: "Remote", host: "127.0.0.1", port: 1)
        model.remoteMachineStore.addMachine(remote)
        model.remoteMachineStore.selectTarget(.remote(remote))
        model.applyProxyGroupsResponse(runtime, proxyProviders: [:])
        #expect(model.proxyStore.proxyDialerProxies == ["leaf": "Runtime"])
        model.applyProxyGroupsResponse(ProxyGroupsResponse(proxies: [:]), proxyProviders: [:])
        #expect(model.proxyStore.proxyDialerProxies.isEmpty)
    }

    @Test func nestedSelectorResolverGuardsNonSelectorsCyclesAndDepth() {
        let jpManual = ProxyGroup(name: "JP-手动", type: "Selector", now: "JP-01", all: ["JP-01", "JP-02", "PROXY"])
        let jpAuto = ProxyGroup(name: "JP", type: "URLTest", now: "JP-01", all: ["JP-01", "JP-02"])
        let emptyManual = ProxyGroup(name: "Empty-手动", type: "Selector", now: nil, all: [])
        let fallbackGroup = ProxyGroup(name: "Fallback", type: "Fallback", now: "JP-01", all: ["JP-01"])
        let proxy = ProxyGroup(name: "PROXY", type: "Selector", now: "JP-手动", all: ["JP-手动", "JP", "Empty-手动", "Fallback", "PROXY"])
        let groups = [proxy, jpManual, jpAuto, emptyManual, fallbackGroup]

        #expect(NestedSelectorResolver.resolve(named: "JP-手动", in: groups, ancestors: ["PROXY"]) == jpManual)
        #expect(NestedSelectorResolver.resolve(named: "JP", in: groups, ancestors: ["PROXY"]) == nil)
        #expect(NestedSelectorResolver.resolve(named: "Fallback", in: groups, ancestors: ["PROXY"]) == nil)
        #expect(NestedSelectorResolver.resolve(named: "Empty-手动", in: groups, ancestors: ["PROXY"]) == nil)
        #expect(NestedSelectorResolver.resolve(named: "PROXY", in: groups, ancestors: ["PROXY"]) == nil)
        #expect(NestedSelectorResolver.resolve(named: "PROXY", in: groups, ancestors: ["PROXY", "JP-手动"]) == nil)
        #expect(NestedSelectorResolver.resolve(named: "JP-手动", in: groups, ancestors: ["A", "B"]) == nil)
    }

    @Test func cascadeLayoutAndSideLockAdaptToAvailableScreenSpace() throws {
        #expect(AttachedCascadeLayout.resolve(isExpanded: false, side: .right, sideAvailableWidth: 800) == .single(width: 320))
        #expect(AttachedCascadeLayout.resolve(isExpanded: true, side: .right, sideAvailableWidth: 800) == .split(side: .right, primaryWidth: 320, secondaryWidth: 304))
        #expect(AttachedCascadeLayout.resolve(isExpanded: true, side: .left, sideAvailableWidth: 600) == .split(side: .left, primaryWidth: 320, secondaryWidth: 279))
        #expect(AttachedCascadeLayout.resolve(isExpanded: true, side: .right, sideAvailableWidth: 500) == .drillDown(width: 320))

        let context = PanelAnchorContext(
            visibleFrame: CGRect(x: 0, y: 0, width: 1440, height: 900),
            anchorFrameOnScreen: CGRect(x: 820, y: 500, width: 320, height: 40),
            hostWindowFrame: CGRect(x: 800, y: 200, width: 360, height: 640))
        // Right side has 280pt (< 625pt), left side has 800pt; locking .right keeps side pinned instead of jumping.
        let locked = try #require(context.sideAttachedPlacement(
            contentSize: CGSize(width: 320, height: 500),
            preferredWidth: 320,
            maximumHeight: 600,
            screenPadding: 6,
            edgeOverlap: 1,
            preferredSide: .right))
        #expect(locked.attachmentSide == .right)
        #expect(locked.sideAvailableWidth == 275)

        let expandedLeft = try #require(context.sideAttachedPlacement(
            contentSize: CGSize(width: 625, height: 500),
            preferredWidth: 625,
            maximumHeight: 600,
            screenPadding: 6,
            edgeOverlap: 1,
            preferredSide: .left))
        #expect(expandedLeft.attachmentSide == .left)
        #expect(expandedLeft.frame.width == 625)
        #expect(expandedLeft.frame.maxX == 801)
    }
}
