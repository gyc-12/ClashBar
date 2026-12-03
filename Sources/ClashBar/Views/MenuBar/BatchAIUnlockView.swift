import SwiftUI

// swiftlint:disable:next type_name
private typealias T = MenuBarLayoutTokens

struct BatchAIUnlockView: TranslatingView {
    @EnvironmentObject var appViewModel: AppViewModel
    @EnvironmentObject var proxyStore: ProxyStore
    @Environment(\.dismiss) private var dismiss

    let initialGroupName: String

    @State private var selectedGroupName: String
    @State private var target: BatchAIUnlockTarget = .gemini
    @State private var skipTimedOut: Bool = true
    @State private var filter: BatchUnlockFilter = .all
    @State private var searchQuery: String = ""

    @State private var items: [BatchUnlockNodeItem] = []
    @State private var skippedTimedOutCount: Int = 0
    @State private var isStartingCore: Bool = false
    @State private var activeWorkerCount: Int = 0
    @State private var isRunning: Bool = false
    @State private var hasRunOnce: Bool = false
    @State private var errorMessage: String?
    @State private var switchingNode: String?
    @State private var probeTask: Task<Void, Never>?

    init(initialGroupName: String) {
        self.initialGroupName = initialGroupName
        self._selectedGroupName = State(initialValue: initialGroupName)
    }

    private var groups: [ProxyGroup] {
        self.proxyStore.proxyGroups
    }

    private var currentGroup: ProxyGroup? {
        self.groups.first { $0.name == self.selectedGroupName } ?? self.groups.first
    }

    private var isSelectableGroup: Bool {
        guard let type = self.currentGroup?.type?.lowercased() else { return false }
        return ["selector", "select", "urltest", "url-test", "fallback"].contains(type)
    }

    private var sortedItems: [BatchUnlockNodeItem] {
        BatchUnlockCandidateBuilder.sortedItems(self.items)
    }

    private var filteredItems: [BatchUnlockNodeItem] {
        let query = self.searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        return self.sortedItems.filter { item in
            guard self.filter.matches(item.status) else { return false }
            guard !query.isEmpty else { return true }
            return item.nodeName.localizedCaseInsensitiveContains(query)
        }
    }

    private var completedCount: Int {
        self.items.filter { $0.status.isFinished }.count
    }

    private var unlockedCount: Int {
        self.items.filter { $0.status.isUnlocked }.count
    }

    private var restrictedCount: Int {
        self.items.filter { $0.status.isRestricted }.count
    }

    private var failedCount: Int {
        self.items.filter { $0.status.isFailureOrIndeterminate }.count
    }

    private var unlockedNodeNames: [String] {
        BatchUnlockCandidateBuilder.unlockedNodeNames(from: self.items)
    }

    private var currentSelection: BatchUnlockCandidateSelection {
        guard let group = self.currentGroup else {
            return BatchUnlockCandidateSelection(nodes: [], skippedTimedOutCount: 0, skippedBuiltInCount: 0)
        }
        return BatchUnlockCandidateBuilder.candidates(
            from: group.all,
            timedOutNodes: self.proxyStore.timedOutNodes,
            skipTimedOut: self.skipTimedOut)
    }

    var body: some View {
        ModalSheetContainer(
            title: self.tr("ui.batch_unlock.title"),
            subtitle: self.currentGroup?.name,
            symbol: "sparkles",
            width: T.Sheet.wideWidth,
            height: T.Sheet.tallHeight)
        {
            VStack(alignment: .leading, spacing: T.space12) {
                self.controlsCard
                if let errorMessage {
                    SheetNote(
                        text: errorMessage,
                        tint: self.nativeCritical.opacity(T.Opacity.solid),
                        symbol: "exclamationmark.triangle")
                        .appSectionCard(padding: T.space10)
                }
                if self.isRunning || self.hasRunOnce || !self.items.isEmpty {
                    self.resultsCard
                } else {
                    self.readyOverviewCard
                }
            }
        } footer: {
            HStack(spacing: T.space8) {
                if self.isRunning {
                    Button {
                        self.stopProbe()
                    } label: {
                        Label(self.tr("ui.batch_unlock.stop"), systemImage: "stop.fill")
                    }
                    .appBorderedButtonStyle()
                    .tint(self.nativeCritical)
                } else {
                    Button {
                        self.startProbe()
                    } label: {
                        Label(
                            self.tr(self.hasRunOnce ? "ui.batch_unlock.retest" : "ui.batch_unlock.start"),
                            systemImage: self.hasRunOnce ? "arrow.clockwise" : "play.fill")
                    }
                    .appBorderedButtonStyle(prominent: true)
                    .disabled(!self.canStartProbe)
                }

                if self.unlockedCount > 0 {
                    Button {
                        self.appViewModel.copyUnlockedNodes(self.unlockedNodeNames, target: self.target)
                    } label: {
                        Label(
                            self.tr("ui.batch_unlock.copy_unlocked", self.unlockedCount),
                            systemImage: "doc.on.doc")
                    }
                    .appBorderedButtonStyle()
                }

                Spacer(minLength: 0)

                Button(self.tr("ui.action.close")) {
                    self.stopProbe()
                    self.dismiss()
                }
                .keyboardShortcut(.cancelAction)
                .appBorderedButtonStyle()
            }
        }
        .onAppear {
            self.syncPendingItemsFromSelection()
        }
        .onChange(of: self.selectedGroupName) { _ in
            self.stopProbe()
            self.hasRunOnce = false
            self.errorMessage = nil
            self.filter = .all
            self.searchQuery = ""
            self.syncPendingItemsFromSelection()
        }
        .onChange(of: self.target) { _ in
            self.stopProbe()
            self.hasRunOnce = false
            self.errorMessage = nil
            self.filter = .all
            self.syncPendingItemsFromSelection()
        }
        .onChange(of: self.skipTimedOut) { _ in
            guard !self.isRunning else { return }
            self.hasRunOnce = false
            self.errorMessage = nil
            self.syncPendingItemsFromSelection()
        }
        .onDisappear {
            self.stopProbe()
        }
    }

    private var canStartProbe: Bool {
        self.appViewModel.canRunBatchAIUnlock
            && self.currentGroup != nil
            && !self.currentSelection.nodes.isEmpty
    }

    private var controlsCard: some View {
        VStack(alignment: .leading, spacing: T.space10) {
            HStack(spacing: T.space10) {
                VStack(alignment: .leading, spacing: T.space4) {
                    Text(self.tr("ui.batch_unlock.group_label"))
                        .font(.app(size: T.FontSize.caption, weight: .medium))
                        .foregroundStyle(.secondary)
                    if let group = self.currentGroup {
                        Picker("", selection: Binding(
                            get: { group.name },
                            set: { self.selectedGroupName = $0 }))
                        {
                            ForEach(self.groups, id: \.name) { item in
                                Text(verbatim: item.name).tag(item.name)
                            }
                        }
                        .labelsHidden()
                        .disabled(self.isRunning)
                    } else {
                        Text(self.tr("ui.empty.proxy_groups"))
                            .font(.app(size: T.FontSize.callout))
                            .foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                VStack(alignment: .leading, spacing: T.space4) {
                    Text(self.tr("ui.batch_unlock.target_label"))
                        .font(.app(size: T.FontSize.caption, weight: .medium))
                        .foregroundStyle(.secondary)
                    Picker("", selection: self.$target) {
                        ForEach(BatchAIUnlockTarget.allCases) { item in
                            Text(verbatim: item.displayName).tag(item)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.segmented)
                    .disabled(self.isRunning)
                }
                .frame(width: 214, alignment: .leading)
            }

            Divider().opacity(0.4)

            HStack(spacing: T.space8) {
                Toggle(isOn: self.$skipTimedOut) {
                    Text(self.tr("ui.batch_unlock.skip_timed_out"))
                        .font(.app(size: T.FontSize.callout, weight: .medium))
                }
                .toggleStyle(.checkbox)
                .disabled(self.isRunning)

                if self.skippedTimedOutCount > 0 {
                    SemanticTag(
                        text: self.tr("ui.batch_unlock.skipped_count", self.skippedTimedOutCount),
                        tint: self.nativeWarning,
                        monospaced: false)
                }

                Spacer(minLength: 0)

                Text(self.tr("ui.batch_unlock.node_count", self.currentSelection.nodes.count))
                    .font(.appMono(size: T.FontSize.caption, weight: .medium))
                    .foregroundStyle(.secondary)
            }

            if let unavailableKey = self.appViewModel.batchAIUnlockUnavailableReasonKey {
                SheetNote(
                    text: self.tr(unavailableKey),
                    tint: self.nativeWarning,
                    symbol: "exclamationmark.triangle")
            } else {
                SheetNote(
                    text: self.tr("ui.batch_unlock.isolation_note"),
                    tint: self.nativeInfo,
                    symbol: "lock.shield")
            }
        }
        .appSectionCard(padding: T.space12)
    }

    private var readyOverviewCard: some View {
        VStack(alignment: .leading, spacing: T.space6) {
            AppSectionHeader(self.tr("ui.batch_unlock.results_title"), count: "0")
            Text(self.tr("ui.batch_unlock.empty_nodes"))
                .font(.app(size: T.FontSize.callout))
                .foregroundStyle(.secondary)
        }
        .appSectionCard(padding: T.space12)
    }

    private var resultsCard: some View {
        VStack(alignment: .leading, spacing: T.space8) {
            HStack(spacing: T.space8) {
                AppSectionHeader(
                    self.tr("ui.batch_unlock.results_title"),
                    count: "\(self.completedCount)/\(self.items.count)")
                {
                    if self.isRunning {
                        HStack(spacing: T.space4) {
                            ProgressView().controlSize(.mini)
                            Text(self.isStartingCore
                                ? self.tr("ui.batch_unlock.starting_core")
                                : self.tr("ui.batch_unlock.running_workers", self.activeWorkerCount))
                                .font(.app(size: T.FontSize.caption, weight: .medium))
                                .foregroundStyle(self.nativeInfo)
                        }
                    }
                }
            }

            if self.isRunning || self.hasRunOnce {
                ProgressView(value: Double(self.completedCount), total: Double(max(1, self.items.count)))
                    .progressViewStyle(.linear)
                    .tint(self.unlockedCount > 0 ? self.nativePositive : self.nativeInfo)
            }

            HStack(spacing: T.space4) {
                self.filterChip(
                    title: self.tr("ui.batch_unlock.filter.all"),
                    count: self.items.count,
                    selected: self.filter == .all) { self.filter = .all }
                self.filterChip(
                    title: self.tr("ui.batch_unlock.filter.unlocked"),
                    count: self.unlockedCount,
                    selected: self.filter == .unlocked) { self.filter = .unlocked }
                self.filterChip(
                    title: self.tr("ui.batch_unlock.filter.restricted"),
                    count: self.restrictedCount,
                    selected: self.filter == .restricted) { self.filter = .restricted }
                self.filterChip(
                    title: self.tr("ui.batch_unlock.filter.failed"),
                    count: self.failedCount,
                    selected: self.filter == .failed) { self.filter = .failed }
                Spacer(minLength: 0)
            }

            if self.items.count > 8 {
                self.filterTextField(self.tr("ui.batch_unlock.search_placeholder"), text: self.$searchQuery)
            }

            if self.filteredItems.isEmpty {
                HStack(spacing: T.space8) {
                    Text(self.tr("ui.batch_unlock.empty_filtered"))
                        .font(.app(size: T.FontSize.callout))
                        .foregroundStyle(.secondary)
                    Spacer(minLength: 0)
                    if self.filter != .all || !self.searchQuery.isEmpty {
                        Button(self.tr("ui.action.reset_filters")) {
                            self.filter = .all
                            self.searchQuery = ""
                        }
                        .appBorderedButtonStyle()
                        .controlSize(.small)
                    }
                }
                .padding(.vertical, T.space8)
            } else {
                VStack(spacing: 0) {
                    let rows = self.filteredItems
                    ForEach(Array(rows.enumerated()), id: \.element.id) { index, item in
                        BatchUnlockResultRow(
                            item: item,
                            isCurrentSelection: item.nodeName == self.currentGroup?.now,
                            canSwitch: self.isSelectableGroup,
                            isSwitching: self.switchingNode == item.nodeName,
                            showsDivider: index < rows.count - 1,
                            statusLabel: self.statusBadgeText(for: item.status),
                            statusTint: self.statusTint(for: item.status),
                            currentLabel: self.tr("ui.batch_unlock.current_badge"),
                            useLabel: self.tr("ui.batch_unlock.use_node"),
                            inUseLabel: self.tr("ui.batch_unlock.in_use"))
                        {
                            self.switchToNode(item.nodeName)
                        }
                    }
                }
            }
        }
        .appSectionCard(padding: T.space12)
    }

    private func syncPendingItemsFromSelection() {
        let selection = self.currentSelection
        self.skippedTimedOutCount = selection.skippedTimedOutCount
        self.items = selection.nodes.enumerated().map { idx, node in
            BatchUnlockNodeItem(nodeName: node, orderIndex: idx, status: .pending)
        }
    }

    private func startProbe() {
        self.stopProbe()
        self.errorMessage = nil

        let selection = self.currentSelection
        self.skippedTimedOutCount = selection.skippedTimedOutCount
        guard !selection.nodes.isEmpty else {
            self.items = []
            self.errorMessage = self.tr("ui.batch_unlock.empty_nodes")
            return
        }

        let context: (probe: BatchAIUnlockProbe, configData: Data, selectedNodes: [String: String])
        do {
            context = try self.appViewModel.makeBatchAIUnlockContext()
        } catch let error as BatchAIUnlockError {
            self.errorMessage = self.errorText(for: error)
            return
        } catch {
            self.errorMessage = error.localizedDescription
            return
        }

        self.items = selection.nodes.enumerated().map { idx, node in
            BatchUnlockNodeItem(nodeName: node, orderIndex: idx, status: .pending)
        }
        self.isRunning = true
        self.isStartingCore = true
        self.activeWorkerCount = 0
        self.hasRunOnce = true

        let target = self.target
        let nodes = selection.nodes
        self.probeTask = Task {
            do {
                try await context.probe.run(
                    configData: context.configData,
                    nodes: nodes,
                    target: target,
                    selectedNodes: context.selectedNodes)
                { event in
                    await MainActor.run {
                        self.apply(event)
                    }
                }
                await MainActor.run {
                    self.isRunning = false
                    self.isStartingCore = false
                    self.probeTask = nil
                }
            } catch is CancellationError {
                await MainActor.run {
                    self.finishAsCancelled()
                }
            } catch let error as BatchAIUnlockError {
                await MainActor.run {
                    self.errorMessage = self.errorText(for: error)
                    self.finishAsCancelled()
                }
            } catch {
                await MainActor.run {
                    self.errorMessage = error.localizedDescription
                    self.finishAsCancelled()
                }
            }
        }
    }

    private func stopProbe() {
        self.probeTask?.cancel()
        self.probeTask = nil
        if self.isRunning {
            self.finishAsCancelled()
        }
    }

    private func finishAsCancelled() {
        self.isRunning = false
        self.isStartingCore = false
        self.probeTask = nil
        for idx in self.items.indices where self.items[idx].status == .checking {
            self.items[idx].status = .pending
        }
    }

    private func apply(_ event: BatchAIUnlockEvent) {
        switch event {
        case .startingCore:
            self.isStartingCore = true
        case let .running(workerCount):
            self.isStartingCore = false
            self.activeWorkerCount = workerCount
        case let .nodeChecking(nodeName):
            if let idx = self.items.firstIndex(where: { $0.nodeName == nodeName }) {
                self.items[idx].status = .checking
            }
        case let .nodeCompleted(nodeName, result, elapsedMs):
            if let idx = self.items.firstIndex(where: { $0.nodeName == nodeName }) {
                self.items[idx].status = .completed(result: result, elapsedMs: elapsedMs)
            }
        }
    }

    private func switchToNode(_ nodeName: String) {
        guard let group = self.currentGroup, self.isSelectableGroup, self.switchingNode == nil else { return }
        self.switchingNode = nodeName
        Task {
            await self.appViewModel.switchProxy(group: group.name, target: nodeName)
            self.switchingNode = nil
        }
    }

    private func statusBadgeText(for status: BatchUnlockStatus) -> String {
        switch status {
        case .pending:
            self.tr("ui.batch_unlock.status.pending")
        case .checking:
            self.tr("ui.batch_unlock.status.checking")
        case let .completed(result, _):
            switch result {
            case let .regionSupported(code):
                self.tr("ui.sites.supported", code)
            case let .regionRestricted(code):
                if let code {
                    self.tr("ui.sites.restricted_region", code)
                } else {
                    self.tr("ui.sites.restricted")
                }
            case .indeterminate:
                self.tr("ui.sites.indeterminate")
            case .timeout:
                self.tr("ui.common.timeout")
            case .unreachable:
                self.tr("ui.sites.unreachable")
            case .proxyUnavailable:
                self.tr("ui.sites.proxy_unavailable")
            case .proxyAuthRequired:
                self.tr("ui.sites.proxy_auth_required")
            case .controllerError:
                self.tr("ui.sites.controller_error")
            case let .reachable(ms):
                self.tr("ui.common.latency_ms", ms)
            }
        }
    }

    private func statusTint(for status: BatchUnlockStatus) -> Color {
        switch status {
        case .pending:
            self.nativeSecondaryLabel
        case .checking:
            self.nativeInfo
        case let .completed(result, _):
            switch result {
            case .regionSupported, .reachable:
                self.nativePositive
            case .regionRestricted:
                self.nativeWarning
            case .indeterminate:
                self.nativeSecondaryLabel
            case .timeout, .unreachable, .proxyUnavailable, .proxyAuthRequired, .controllerError:
                self.nativeCritical
            }
        }
    }

    private func errorText(for error: BatchAIUnlockError) -> String {
        switch error {
        case .remoteTargetUnsupported:
            self.tr("ui.batch_unlock.error.remote_unsupported")
        case .coreBinaryUnavailable:
            self.tr("ui.batch_unlock.error.binary_unavailable")
        case .configUnavailable:
            self.tr("ui.batch_unlock.error.config_unavailable")
        case .noTestableNodes:
            self.tr("ui.batch_unlock.empty_nodes")
        case let .probeStartupFailed(detail):
            self.tr("ui.batch_unlock.error.startup_failed", detail)
        }
    }
}

private struct BatchUnlockResultRow: View {
    let item: BatchUnlockNodeItem
    let isCurrentSelection: Bool
    let canSwitch: Bool
    let isSwitching: Bool
    let showsDivider: Bool
    let statusLabel: String
    let statusTint: Color
    let currentLabel: String
    let useLabel: String
    let inUseLabel: String
    let onSwitch: () -> Void

    @State private var isHovered = false

    var body: some View {
        HStack(spacing: T.space6) {
            self.leadingIcon
                .frame(width: 16, height: 16)

            HStack(spacing: T.space4) {
                Text(self.item.nodeName)
                    .font(.app(size: T.FontSize.callout, weight: self.isCurrentSelection ? .semibold : .medium))
                    .foregroundStyle(nativePrimaryLabel)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .help(self.item.nodeName)
                if self.isCurrentSelection {
                    SemanticTag(text: self.currentLabel, tint: nativeAccent, monospaced: false)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if let ms = self.item.status.elapsedMs {
                Text("\(ms) ms")
                    .font(.appMono(size: T.FontSize.caption))
                    .foregroundStyle(nativeTertiaryLabel)
                    .lineLimit(1)
                    .fixedSize()
            }

            SemanticTag(text: self.statusLabel, tint: self.statusTint, monospaced: false)

            if self.canSwitch {
                if self.isCurrentSelection {
                    Text(self.inUseLabel)
                        .font(.app(size: T.FontSize.caption, weight: .medium))
                        .foregroundStyle(nativeAccent)
                        .padding(.horizontal, T.space6)
                        .padding(.vertical, T.space2)
                        .fixedSize()
                } else {
                    Button {
                        self.onSwitch()
                    } label: {
                        Group {
                            if self.isSwitching {
                                ProgressView().controlSize(.mini)
                            } else {
                                Text(self.useLabel)
                                    .font(.app(size: T.FontSize.caption, weight: .medium))
                            }
                        }
                        .padding(.horizontal, T.space6)
                        .padding(.vertical, T.space2)
                        .foregroundStyle(self.item.status.isUnlocked ? nativeAccent : nativeSecondaryLabel)
                        .background(
                            Capsule(style: .continuous)
                                .fill(self.item.status.isUnlocked ? nativeAccent.opacity(0.12) : nativeBadgeFill))
                    }
                    .buttonStyle(.plain)
                    .disabled(self.isSwitching)
                    .fixedSize()
                }
            }
        }
        .padding(.horizontal, T.space6)
        .padding(.vertical, T.space6)
        .background(
            self.isCurrentSelection
                ? nativeAccent.opacity(0.08)
                : self.isHovered ? nativeHoverFill.opacity(0.08) : .clear,
            in: RoundedRectangle(cornerRadius: T.cornerRadius, style: .continuous))
        .overlay(alignment: .bottom) {
            if self.showsDivider {
                Divider().opacity(0.4).padding(.leading, 26)
            }
        }
        .onHover { self.isHovered = $0 }
    }

    @ViewBuilder
    private var leadingIcon: some View {
        switch self.item.status {
        case .pending:
            Image(systemName: "circle")
                .font(.app(size: T.FontSize.caption))
                .foregroundStyle(nativeTertiaryLabel)
        case .checking:
            ProgressView().controlSize(.mini)
        case let .completed(result, _):
            switch result {
            case .regionSupported, .reachable:
                Image(systemName: "checkmark.circle.fill")
                    .font(.app(size: T.FontSize.callout, weight: .semibold))
                    .foregroundStyle(nativePositive)
            case .regionRestricted:
                Image(systemName: "xmark.octagon.fill")
                    .font(.app(size: T.FontSize.callout, weight: .semibold))
                    .foregroundStyle(nativeWarning)
            case .indeterminate:
                Image(systemName: "questionmark.circle")
                    .font(.app(size: T.FontSize.callout, weight: .medium))
                    .foregroundStyle(nativeSecondaryLabel)
            case .timeout, .unreachable, .proxyUnavailable, .proxyAuthRequired, .controllerError:
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.app(size: T.FontSize.caption, weight: .semibold))
                    .foregroundStyle(nativeCritical)
            }
        }
    }
}
