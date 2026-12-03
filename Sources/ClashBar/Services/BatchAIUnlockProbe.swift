import Darwin
import Foundation
import Yams

enum BatchAIUnlockTarget: String, CaseIterable, Identifiable, Sendable {
    case gemini = "Gemini"
    case chatGPT = "ChatGPT"
    case claude = "Claude"

    var id: Self { self }

    var displayName: String {
        self.rawValue
    }

    var symbol: String {
        switch self {
        case .gemini: "sparkles"
        case .chatGPT: "bubble.left.and.text.bubble.right"
        case .claude: "brain"
        }
    }

    func check(
        proxy: URL,
        fetch: @Sendable (URL, String) async throws -> GeminiPage = GeminiRegionProbe.fetchPage) async -> SiteCheckResult
    {
        switch self {
        case .gemini:
            await GeminiRegionProbe.check(proxy: proxy, fetch: fetch)
        case .chatGPT:
            await GeminiRegionProbe.checkChatGPT(proxy: proxy, fetch: fetch)
        case .claude:
            await NetworkDiagnosticsProbe.checkClaude(proxy: proxy, fetch: fetch)
        }
    }
}

enum BatchUnlockStatus: Equatable, Sendable {
    case pending
    case checking
    case completed(result: SiteCheckResult, elapsedMs: Int)

    var isUnlocked: Bool {
        if case .completed(.regionSupported, _) = self { return true }
        return false
    }

    var isRestricted: Bool {
        if case .completed(.regionRestricted, _) = self { return true }
        return false
    }

    var isFailureOrIndeterminate: Bool {
        guard case let .completed(result, _) = self else { return false }
        switch result {
        case .regionSupported, .regionRestricted:
            return false
        default:
            return true
        }
    }

    var isFinished: Bool {
        if case .completed = self { return true }
        return false
    }

    var sortTier: Int {
        switch self {
        case let .completed(result, _):
            switch result {
            case .regionSupported: 0
            case .indeterminate: 2
            case .regionRestricted: 3
            case .reachable: 0
            case .timeout, .unreachable, .proxyUnavailable, .proxyAuthRequired, .controllerError: 4
            }
        case .checking: 1
        case .pending: 5
        }
    }

    var elapsedMs: Int? {
        if case let .completed(_, ms) = self { return ms }
        return nil
    }
}

struct BatchUnlockNodeItem: Identifiable, Equatable, Sendable {
    let id: String
    let nodeName: String
    let orderIndex: Int
    var status: BatchUnlockStatus

    init(nodeName: String, orderIndex: Int, status: BatchUnlockStatus = .pending) {
        self.id = nodeName
        self.nodeName = nodeName
        self.orderIndex = orderIndex
        self.status = status
    }
}

enum BatchUnlockFilter: String, CaseIterable, Identifiable, Sendable {
    case all
    case unlocked
    case restricted
    case failed

    var id: Self { self }

    func matches(_ status: BatchUnlockStatus) -> Bool {
        switch self {
        case .all: true
        case .unlocked: status.isUnlocked
        case .restricted: status.isRestricted
        case .failed: status.isFailureOrIndeterminate
        }
    }
}

struct BatchUnlockCandidateSelection: Equatable, Sendable {
    let nodes: [String]
    let skippedTimedOutCount: Int
    let skippedBuiltInCount: Int
}

enum BatchUnlockCandidateBuilder {
    static let builtInTargets: Set<String> = [
        "DIRECT",
        "REJECT",
        "REJECT-DROP",
        "PASS",
        "COMPATIBLE",
    ]

    static func candidates(
        from allNodes: [String],
        timedOutNodes: Set<String>,
        skipTimedOut: Bool) -> BatchUnlockCandidateSelection
    {
        var seen = Set<String>()
        var result: [String] = []
        var skippedTimedOut = 0
        var skippedBuiltIn = 0

        for raw in allNodes {
            let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty, seen.insert(trimmed).inserted else { continue }
            if self.builtInTargets.contains(trimmed.uppercased()) {
                skippedBuiltIn += 1
                continue
            }
            if skipTimedOut, timedOutNodes.contains(trimmed) {
                skippedTimedOut += 1
                continue
            }
            result.append(trimmed)
        }

        return BatchUnlockCandidateSelection(
            nodes: result,
            skippedTimedOutCount: skippedTimedOut,
            skippedBuiltInCount: skippedBuiltIn)
    }

    static func sortedItems(_ items: [BatchUnlockNodeItem]) -> [BatchUnlockNodeItem] {
        items.sorted { lhs, rhs in
            if lhs.status.sortTier != rhs.status.sortTier {
                return lhs.status.sortTier < rhs.status.sortTier
            }
            if lhs.status.isUnlocked, rhs.status.isUnlocked,
               let lms = lhs.status.elapsedMs, let rms = rhs.status.elapsedMs, lms != rms
            {
                return lms < rms
            }
            return lhs.orderIndex < rhs.orderIndex
        }
    }

    static func unlockedNodeNames(from items: [BatchUnlockNodeItem]) -> [String] {
        self.sortedItems(items)
            .filter { $0.status.isUnlocked }
            .map(\.nodeName)
    }
}

enum BatchAIUnlockEvent: Equatable, Sendable {
    case startingCore
    case running(workerCount: Int)
    case nodeChecking(nodeName: String)
    case nodeCompleted(nodeName: String, result: SiteCheckResult, elapsedMs: Int)
}

enum BatchAIUnlockError: Error, Equatable, Sendable {
    case remoteTargetUnsupported
    case coreBinaryUnavailable
    case configUnavailable
    case noTestableNodes
    case probeStartupFailed(String)
}

struct BatchUnlockWorkerSlot: Equatable, Sendable {
    let index: Int
    let listenerName: String
    let groupName: String
    let port: UInt16

    var proxyURL: URL {
        URL(string: "http://127.0.0.1:\(self.port)")!
    }
}

private actor BatchNodeCursor {
    private let nodes: [String]
    private var nextIndex = 0

    init(nodes: [String]) {
        self.nodes = nodes
    }

    func next() -> String? {
        guard self.nextIndex < self.nodes.count else { return nil }
        let node = self.nodes[self.nextIndex]
        self.nextIndex += 1
        return node
    }
}

/// Runs concurrent per-node AI unlock checks in an isolated temporary mihomo instance using dedicated loopback listeners.
struct BatchAIUnlockProbe: Sendable {
    static let defaultConcurrency = 5
    static let maxConcurrency = 8
    static let workerGroupPrefix = "__clashbar_unlock_"
    static let listenerNamePrefix = "cb-unlock-"

    let binary: String
    let home: URL
    let startupTimeout: Duration

    init(binary: String, home: URL, startupTimeout: Duration = .seconds(25)) {
        self.binary = binary
        self.home = home
        self.startupTimeout = startupTimeout
    }

    struct PreparedProbeConfig {
        let yaml: String
        let expectedProviders: Set<String>
        let workerSpecs: [(index: Int, listenerName: String, groupName: String)]
    }

    static func buildProbeConfig(
        configData: Data,
        home: URL,
        tempDirectory: URL,
        selectedNodes: [String: String],
        workerCount: Int,
        secret: String) throws -> PreparedProbeConfig
    {
        let service = NativeProxyProviderService()
        let root = try service.expandedConfig(configData)
        var definitions = try service.providerFields(root)

        var config: Node = [
            "external-controller": "127.0.0.1:0",
            "secret": Node(secret),
            "log-level": "info",
            "mode": "rule",
        ]
        for key in ["proxies", "proxy-groups", "hosts", "ipv6", "tls"] {
            if let value = root[key] {
                config[key] = value
            }
        }

        for index in definitions.indices {
            var value = definitions[index].1
            let type = value["type"]?.string
            if type == "http" || type == "file" {
                let target = tempDirectory.appendingPathComponent("provider-\(index).yaml")
                if let original = ProxyProviderProbe.cacheURL(of: value, home: home)?.resolvingSymlinksInPath(),
                   (try? original.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true,
                   FileManager.default.isReadableFile(atPath: original.path)
                {
                    try FileManager.default.copyItem(at: original, to: target)
                    value["path"] = Node(target.lastPathComponent)
                } else if type == "http" {
                    value["path"] = Node(target.lastPathComponent)
                }
                value["interval"] = 0
            }
            value["health-check"] = ["enable": self.falseNode]
            definitions[index].1 = value
        }

        if !definitions.isEmpty {
            config["proxy-providers"] = Node(definitions.map { (Node($0.0, Tag(.str), .singleQuoted), $0.1) })
        }

        var existingGroupNames: [String] = []
        var sanitizedGroups: [Node] = []
        if let groups = config["proxy-groups"]?.array() {
            sanitizedGroups = groups.map { original in
                var group = original
                if let name = group["name"]?.string {
                    existingGroupNames.append(name)
                    if let selected = selectedNodes[name],
                       group["type"]?.string == "select",
                       var proxies = group["proxies"]?.array(),
                       let idx = proxies.firstIndex(where: { $0.string == selected }),
                       idx > 0
                    {
                        let chosen = proxies.remove(at: idx)
                        proxies.insert(chosen, at: 0)
                        group["proxies"] = Node(proxies, .implicit, .block)
                    }
                }
                group["url"] = "http://127.0.0.1:1/"
                group["interval"] = 86400
                return group
            }
        }

        let clampedWorkers = max(1, min(self.maxConcurrency, workerCount))
        var workerSpecs: [(index: Int, listenerName: String, groupName: String)] = []
        var listeners: [Node] = []

        var baseWorkerProxies = existingGroupNames.map { Node($0) }
        baseWorkerProxies.append(Node("DIRECT"))

        for idx in 0..<clampedWorkers {
            let groupName = "\(self.workerGroupPrefix)\(idx)"
            let listenerName = "\(self.listenerNamePrefix)\(idx)"
            workerSpecs.append((idx, listenerName, groupName))

            let workerGroup: Node = [
                "name": Node(groupName),
                "type": "select",
                "include-all": self.trueNode,
                "proxies": Node(baseWorkerProxies, .implicit, .block),
            ]
            sanitizedGroups.append(workerGroup)

            let listener: Node = [
                "name": Node(listenerName),
                "type": "http",
                "port": Node("0", Tag(.int)),
                "listen": "127.0.0.1",
                "proxy": Node(groupName),
            ]
            listeners.append(listener)
        }

        config["proxy-groups"] = Node(sanitizedGroups, .implicit, .block)
        config["listeners"] = Node(listeners, .implicit, .block)
        config["rules"] = Node([Node("MATCH,DIRECT")], .implicit, .block)

        let yaml = try service.renderConfig(config)
        return PreparedProbeConfig(
            yaml: yaml,
            expectedProviders: Set(definitions.map(\.0)),
            workerSpecs: workerSpecs)
    }

    static func parseControllerPort(from logText: String) -> UInt16? {
        guard let range = logText.range(of: "RESTful API listening at: 127.0.0.1:") else { return nil }
        let digits = logText[range.upperBound...].prefix(while: \.isNumber)
        guard let port = UInt16(digits), port > 0 else { return nil }
        return port
    }

    static func parseListenerPort(named listenerName: String, from logText: String) -> UInt16? {
        let marker = "HTTP[\(listenerName)] proxy listening at: 127.0.0.1:"
        guard let range = logText.range(of: marker) else { return nil }
        let digits = logText[range.upperBound...].prefix(while: \.isNumber)
        guard let port = UInt16(digits), port > 0 else { return nil }
        return port
    }

    func run(
        configData: Data,
        nodes: [String],
        target: BatchAIUnlockTarget,
        selectedNodes: [String: String] = [:],
        concurrency: Int = defaultConcurrency,
        fetch: @escaping @Sendable (URL, String) async throws -> GeminiPage = GeminiRegionProbe.fetchPage,
        onEvent: @escaping @Sendable (BatchAIUnlockEvent) async -> Void) async throws
    {
        guard !nodes.isEmpty else { throw BatchAIUnlockError.noTestableNodes }
        guard FileManager.default.isExecutableFile(atPath: self.binary) else {
            throw BatchAIUnlockError.coreBinaryUnavailable
        }

        await onEvent(.startingCore)

        let workerCount = min(max(1, min(Self.maxConcurrency, concurrency)), nodes.count)
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("clashbar-batch-unlock-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(
            at: directory,
            withIntermediateDirectories: false,
            attributes: [.posixPermissions: 0o700])
        defer { try? FileManager.default.removeItem(at: directory) }

        let secret = UUID().uuidString
        let prepared = try Self.buildProbeConfig(
            configData: configData,
            home: self.home,
            tempDirectory: directory,
            selectedNodes: selectedNodes,
            workerCount: workerCount,
            secret: secret)

        let configFile = directory.appendingPathComponent("config.yaml")
        let logFile = directory.appendingPathComponent("probe.log")
        try Data(prepared.yaml.utf8).write(to: configFile)
        guard FileManager.default.createFile(
            atPath: logFile.path,
            contents: nil,
            attributes: [.posixPermissions: 0o600])
        else {
            throw BatchAIUnlockError.probeStartupFailed("Unable to create probe log file.")
        }

        let handle = try FileHandle(forWritingTo: logFile)
        defer { try? handle.close() }

        let process = Process()
        process.executableURL = URL(fileURLWithPath: self.binary)
        process.currentDirectoryURL = directory
        process.arguments = ["-d", directory.path, "-f", configFile.path]
        process.environment = ProcessInfo.processInfo.environment.filter { key, _ in
            !key.hasPrefix("CLASH_") && !key.lowercased().hasSuffix("_proxy")
        }
        process.standardOutput = handle
        process.standardError = handle
        try process.run()
        defer {
            if process.isRunning {
                _ = Darwin.kill(process.processIdentifier, SIGKILL)
            }
        }

        let (client, workers) = try await self.waitUntilReady(
            process: process,
            logFile: logFile,
            secret: secret,
            prepared: prepared)

        try Task.checkCancellation()
        await onEvent(.running(workerCount: workers.count))

        let cursor = BatchNodeCursor(nodes: nodes)
        try await withThrowingTaskGroup(of: Void.self) { group in
            for worker in workers {
                group.addTask {
                    while let node = await cursor.next() {
                        try Task.checkCancellation()
                        await onEvent(.nodeChecking(nodeName: node))
                        let startedAt = ContinuousClock.now
                        let outcome: SiteCheckResult
                        do {
                            try await client.requestNoResponse(.switchProxy(name: worker.groupName, target: node))
                            try Task.checkCancellation()
                            outcome = await target.check(proxy: worker.proxyURL, fetch: fetch)
                        } catch is CancellationError {
                            throw CancellationError()
                        } catch {
                            outcome = .unreachable
                        }
                        try Task.checkCancellation()
                        let elapsed = ContinuousClock.now - startedAt
                        let elapsedMs = max(1, Int(elapsed.components.seconds * 1000)
                            + Int(elapsed.components.attoseconds / 1_000_000_000_000_000))
                        await onEvent(.nodeCompleted(nodeName: node, result: outcome, elapsedMs: elapsedMs))
                    }
                }
            }
            try await group.waitForAll()
        }
    }

    private func waitUntilReady(
        process: Process,
        logFile: URL,
        secret: String,
        prepared: PreparedProbeConfig) async throws -> (MihomoAPIService, [BatchUnlockWorkerSlot])
    {
        let clock = ContinuousClock()
        let deadline = clock.now + self.startupTimeout
        var client: MihomoAPIService?
        var resolvedSlots: [Int: BatchUnlockWorkerSlot] = [:]

        while clock.now < deadline, process.isRunning {
            try Task.checkCancellation()
            let text = (try? String(contentsOf: logFile, encoding: .utf8)) ?? ""

            if client == nil, let ctrlPort = Self.parseControllerPort(from: text) {
                client = MihomoAPIService(controller: "127.0.0.1:\(ctrlPort)", secret: secret)
            }

            for spec in prepared.workerSpecs where resolvedSlots[spec.index] == nil {
                if let port = Self.parseListenerPort(named: spec.listenerName, from: text) {
                    resolvedSlots[spec.index] = BatchUnlockWorkerSlot(
                        index: spec.index,
                        listenerName: spec.listenerName,
                        groupName: spec.groupName,
                        port: port)
                }
            }

            if let client, resolvedSlots.count == prepared.workerSpecs.count {
                let providersReady: Bool
                if prepared.expectedProviders.isEmpty {
                    providersReady = true
                } else if let summary: ProviderSummary = try? await client.request(.proxyProviders) {
                    let failed = prepared.expectedProviders.filter {
                        text.contains("initial proxy provider \($0) error:")
                    }
                    let loaded = prepared.expectedProviders.filter {
                        !(summary.providers[$0]?.proxies ?? []).isEmpty
                    }
                    providersReady = loaded.count + failed.count >= prepared.expectedProviders.count
                } else {
                    providersReady = false
                }

                if providersReady, let _: ProxyGroupsResponse = try? await client.request(.proxies) {
                    let ordered = prepared.workerSpecs.compactMap { resolvedSlots[$0.index] }
                    return (client, ordered)
                }
            }

            try await Task.sleep(for: .milliseconds(120))
        }

        let tail = ((try? String(contentsOf: logFile, encoding: .utf8)) ?? "")
            .split(separator: "\n")
            .suffix(6)
            .joined(separator: " | ")
        throw BatchAIUnlockError.probeStartupFailed(tail.isEmpty ? "Probe core exited before listeners became ready." : tail)
    }

    private static var falseNode: Node { Node("false", Tag(.bool)) }
    private static var trueNode: Node { Node("true", Tag(.bool)) }
}
