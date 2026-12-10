import SwiftUI

// swiftlint:disable:next type_name
private typealias T = MenuBarLayoutTokens

extension ProxyTabView {
    var proxyProvidersSection: some View {
        let document = appViewModel.nativeProxyProviderDocument
        let entries = Dictionary(uniqueKeysWithValues: (document?.entries ?? []).map { ($0.name, $0) })
        let usingNative = appViewModel.canManageProxyProviders && document != nil
        let providers = usingNative ? (document?.entries.map(\.name) ?? []) : proxyStore.sortedProxyProviderNames
        let usingRuntime = !usingNative || appViewModel.nativeProvidersMatchRunningConfig

        return VStack(alignment: .leading, spacing: T.space6) {
            self.nodesSectionHeader(
                tr("ui.section.proxy_providers"),
                symbol: "externaldrive.fill",
                count: "\(providers.count)")
            {
                HStack(spacing: T.space2) {
                    if appViewModel.canManageProxyProviders {
                        self.compactIconButton(
                            symbol: "plus",
                            label: tr("ui.proxy_provider.add"),
                            tint: nativeInfo.opacity(T.Opacity.solid),
                            size: T.compactRowHeight,
                            fontSize: T.FontSize.callout)
                        {
                            appViewModel.openProxyProviderEditor(.add)
                        }
                        .disabled(!appViewModel.canStartProxyProviderEdit)
                    }
                    let label = tr(isProxyProvidersCollapsed ? "ui.action.expand" : "ui.action.collapse")
                    self.compactIconButton(
                        symbol: isProxyProvidersCollapsed ? "chevron.right" : "chevron.down",
                        label: label,
                        tint: nativePrimaryLabel,
                        size: T.compactRowHeight,
                        fontSize: T.FontSize.caption)
                    {
                        withAnimation(.easeInOut(duration: 0.16)) {
                            isProxyProvidersCollapsed.toggle()
                        }
                    }
                }
            }

            if let message = appViewModel.nativeProxyProviderError ?? appViewModel.nativeProxyProviderNotice {
                SheetNote(text: message).padding(.horizontal, T.space4)
            }
            if providers.isEmpty && !isProxyProvidersCollapsed {
                SheetNote(text: tr("ui.empty.proxy_providers")).padding(.vertical, T.space8)
            } else if !isProxyProvidersCollapsed {
                VStack(spacing: T.space2) {
                    ForEach(providers, id: \.self) { name in
                        let entry = entries[name]
                        self.proxyProviderRow(name: name,
                            detail: usingRuntime && entry?.enabled != false ? proxyStore.proxyProvidersDetail[name] : nil,
                            entry: entry, usingRuntime: usingRuntime)
                    }
                }
            }
        }
        .appSectionCard()
    }

    func proxyProviderRow(name: String, detail: ProviderDetail?, entry: NativeProxyProvider?, usingRuntime: Bool) -> some View {
        let nodeCount = detail?.proxies?.count ?? 0
        let updatedText = ValueFormatter.relativeTime(from: detail?.updatedAt, language: language)
        let expireSeconds = detail?.subscriptionInfo?.expire
        let expireText = ValueFormatter.daysUntilExpiryShort(from: expireSeconds, language: language)
        let expireColor: Color = expireSeconds == 0 ? nativeSecondaryLabel : nativeWarning
        let upload = detail?.subscriptionInfo?.upload
        let download = detail?.subscriptionInfo?.download
        let total = detail?.subscriptionInfo?.total
        let usedRatio: Double? = {
            guard let total, total > 0, let upload, let download else { return nil }
            let used = upload + download
            return min(max(Double(used) / Double(total), 0), 1)
        }()
        let rowHorizontalPadding = T.space4
        let isUpdating = proxyStore.providerUpdating.contains(name)
        let hovered = hoveredProviderName == name
        let updateTimeWidth: CGFloat = 44

        let hasSubscription = detail?.subscriptionInfo != nil
        let status: String? = if entry?.enabled == false { tr("ui.proxy_provider.disabled") }
            else if entry != nil && !usingRuntime { tr(appViewModel.isRuntimeRunning ? "ui.proxy_provider.pending" : "ui.proxy_provider.stopped") }
            else if entry != nil && nodeCount == 0 { tr("ui.proxy_provider.unloaded") }
            else { nil }

        return VStack(alignment: .leading, spacing: T.space6) {
            HStack(alignment: .center, spacing: T.space6) {
                Image(systemName: "externaldrive.fill")
                    .font(.app(size: T.FontSize.caption, weight: .semibold))
                    .foregroundStyle(nativeTeal.opacity(T.Opacity.solid))
                    .frame(width: T.rowLeadingIcon, height: T.rowLeadingIcon)

                HStack(alignment: .center, spacing: T.space4) {
                    HStack(alignment: .center, spacing: T.space4) {
                        Text(name)
                            .font(.app(size: T.FontSize.body, weight: .semibold))
                            .foregroundStyle(nativePrimaryLabel)
                            .lineLimit(1)
                            .layoutPriority(1)

                        if let status {
                            SemanticTag(text: status, tint: entry?.enabled == false ? nativeSecondaryLabel : nativeWarning, monospaced: false)
                        } else {
                            SemanticTag(text: "\(nodeCount)", tint: nativeTeal).fixedSize()
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    if detail != nil {
                        Text(updatedText)
                            .font(.app(size: T.FontSize.caption, weight: .regular))
                            .foregroundStyle(nativeTertiaryLabel)
                            .lineLimit(1)
                            .frame(width: updateTimeWidth, alignment: .trailing)
                    }
                }
                .frame(maxWidth: .infinity)

                HStack(spacing: T.space2) {
                    if detail != nil {
                        self.providerActionButton(.refresh, isLoading: isUpdating, size: 22) {
                            await appViewModel.updateProxyProvider(name: name)
                        }
                        .disabled(appViewModel.isQuickRuleSaving || isUpdating)
                    }
                    if let entry {
                        let toggleLabel = tr(entry.enabled ? "ui.proxy_provider.disable" : "ui.proxy_provider.enable")
                        self.compactIconButton(
                            symbol: entry.enabled ? "pause.circle" : "play.circle",
                            label: toggleLabel,
                            tint: (entry.enabled ? nativeWarning : nativeTeal).opacity(T.Opacity.solid),
                            baseTint: entry.enabled ? nativeSecondaryLabel : nativeTeal,
                            size: 22,
                            fontSize: T.FontSize.callout)
                        {
                            appViewModel.openProxyProviderEditor(entry.enabled ? .disable : .enable, name: name)
                        }
                        .disabled(!appViewModel.canStartProxyProviderEdit)
                    }

                    let providerMenuItems = self.proxyProviderMenuItems(name: name, detail: detail, entry: entry)
                    let canOpenProviderMenu = (detail != nil && nodeCount > 0) || appViewModel.canStartProxyProviderEdit
                    if !providerMenuItems.isEmpty {
                        self.compactIconMenu(
                            symbol: "ellipsis.circle",
                            label: tr("ui.proxy_provider.manage"),
                            tint: nativeInfo.opacity(T.Opacity.solid),
                            size: 22,
                            fontSize: T.FontSize.callout,
                            items: providerMenuItems)
                            .disabled(!canOpenProviderMenu)
                    }
                }
            }

            if hasSubscription {
                VStack(alignment: .leading, spacing: T.space2) {
                    HStack(spacing: 0) {
                        Text(expireText)
                            .font(.app(size: T.FontSize.caption, weight: .regular))
                            .foregroundStyle(expireColor)
                        Spacer(minLength: T.space4)
                        if let upload, let download, let total {
                            let used = upload + download
                            let quotaText =
                                "\(ValueFormatter.bytesCompactNoSpace(used)) / " +
                                "\(ValueFormatter.bytesCompactNoSpace(total))"
                            Text(quotaText)
                                .font(.appMono(size: T.FontSize.caption))
                                .foregroundStyle(nativeSecondaryLabel)
                                .lineLimit(1)
                        }
                    }

                    if let usedRatio {
                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Capsule().fill(Color.primary.opacity(0.065))
                                Capsule()
                                    .fill((usedRatio >= 0.9 ? nativeCritical : usedRatio >= 0.75 ? nativeWarning :
                                            nativeAccent).opacity(T.Opacity.solid))
                                    .frame(width: geo.size.width * usedRatio)
                            }
                        }
                        .frame(height: T.space4)
                    }
                }
                .padding(.leading, T.rowLeadingIcon + T.space6)
                .padding(.trailing, T.space2)
            }
        }
        .padding(.horizontal, rowHorizontalPadding)
        .padding(.vertical, T.space6)
        .background(Color.primary.opacity(0.025), in: RoundedRectangle(cornerRadius: T.cornerRadius, style: .continuous))
        .background(nativeHoverRowBackground(hovered))
        .nativeContextMenu {
            self.proxyProviderMenuItems(name: name, detail: detail, entry: entry)
        }
        .onHover { hoveredProviderName = self.nextHovered(
            current: hoveredProviderName,
            target: name,
            isHovering: $0) }
    }

    func proxyProviderMenuItems(name: String, detail: ProviderDetail?, entry: NativeProxyProvider?) -> [CompactMenuItem] {
        let model = self.appViewModel
        let hasNodes = !(detail?.proxies ?? []).isEmpty
        var items: [CompactMenuItem] = []

        if hasNodes {
            items.append(.action(tr("ui.batch_unlock.menu_action"), symbol: "sparkles") {
                model.batchUnlockSource = .provider(name)
            })
        }

        if entry != nil {
            if !items.isEmpty {
                items.append(.separator)
            }
            let editDisabled = !model.canStartProxyProviderEdit
            items.append(.action(tr("ui.proxy_provider.edit"), isDisabled: editDisabled, symbol: "pencil") {
                model.openProxyProviderEditor(.edit, name: name)
            })
            items.append(.action(tr("ui.proxy_provider.delete"), role: .destructive, isDisabled: editDisabled, symbol: "trash") {
                model.openProxyProviderEditor(.delete, name: name)
            })
        }

        return items
    }

    enum ProviderAction {
        case healthcheck
        case refresh

        var symbol: String {
            switch self {
            case .healthcheck: "gauge.with.dots.needle.50percent"
            case .refresh: "arrow.triangle.2.circlepath"
            }
        }

        var labelKey: String {
            switch self {
            case .healthcheck: "ui.action.test_latency"
            case .refresh: "ui.action.refresh"
            }
        }
    }

    func providerActionButton(
        _ kind: ProviderAction,
        isLoading: Bool = false,
        size: CGFloat = T.compactRowHeight,
        action: @escaping () async -> Void) -> some View
    {
        let tone = kind == .healthcheck ? nativeTeal : nativeInfo
        return self.compactAsyncIconButton(
            symbol: kind.symbol,
            label: tr(kind.labelKey),
            tint: tone.opacity(T.Opacity.solid),
            isLoading: isLoading,
            size: size,
            fontSize: size <= T.rowLeadingIcon ? T.FontSize.caption : T.FontSize.callout,
            hierarchicalSymbol: true,
            action: action)
    }

    var proxyGroupMenuItems: [CompactMenuItem] {
        var items: [CompactMenuItem] = [
            .action(tr("ui.sites.title")) {
                appViewModel.showsSiteChecks = true
            },
            .toggle(tr("ui.groups.fold"), isOn: appViewModel.foldTimeoutNodes) { isOn in
                appViewModel.foldTimeoutNodes = isOn
            },
        ]

        guard appViewModel.canManageProxyProviders,
              let document = appViewModel.nativeProxyProviderDocument
        else {
            return items
        }

        items.append(.action(
            tr("ui.groups.create"),
            isDisabled: !appViewModel.canStartProxyProviderEdit)
        {
            appViewModel.openNewGroupEditor()
        })
        items.append(.submenu(
            tr("ui.groups.edit"),
            isDisabled: !appViewModel.canStartProxyProviderEdit || document.groups.isEmpty,
            items: document.groups.map { group in
                .action(group.name) {
                    appViewModel.openGroupEditor(group.name)
                }
            }))
        return items
    }

    var proxyGroupsSection: some View {
        let groups = rootViewModel.filteredProxyGroups

        return VStack(alignment: .leading, spacing: T.space6) {
            self.nodesSectionHeader(
                tr("ui.section.proxy_groups"),
                symbol: "point.3.connected.trianglepath.dotted",
                count: "\(groups.count)")
            {
                HStack(spacing: T.space2) {
                    self.compactIconMenu(
                        symbol: "ellipsis.circle",
                        label: tr("ui.groups.options"),
                        tint: nativeInfo.opacity(T.Opacity.solid),
                        size: T.compactRowHeight,
                        fontSize: T.FontSize.callout,
                        items: self.proxyGroupMenuItems)
                    self.compactTopIcon(
                        sortGroupNodesByLatency ? "timer" : "list.number",
                        label: tr(
                            sortGroupNodesByLatency
                                ? "ui.action.sort_nodes_default"
                                : "ui.action.sort_nodes_by_latency"),
                        toneOverride: nativeTeal)
                    {
                        sortGroupNodesByLatency.toggle()
                    }
                    .help(
                        tr(
                            sortGroupNodesByLatency
                                ? "ui.action.sort_nodes_default"
                                : "ui.action.sort_nodes_by_latency"))

                    self.compactTopIcon(
                        showLatencyHistory ? "chart.bar.xaxis" : "chart.bar",
                        label: tr(
                            showLatencyHistory
                                ? "ui.action.hide_latency_history"
                                : "ui.action.show_latency_history"),
                        toneOverride: nativeTeal)
                    {
                        showLatencyHistory.toggle()
                    }
                    .help(
                        tr(
                            showLatencyHistory
                                ? "ui.action.hide_latency_history"
                                : "ui.action.show_latency_history"))

                    self.compactTopIcon(
                        hideHiddenProxyGroups ? "eye.slash" : "eye",
                        label: tr(
                            hideHiddenProxyGroups
                                ? "ui.action.show_hidden_proxy_groups"
                                : "ui.action.hide_hidden_proxy_groups"),
                        toneOverride: nativeIndigo)
                    {
                        hideHiddenProxyGroups.toggle()
                    }
                    .help(
                        tr(
                            hideHiddenProxyGroups
                                ? "ui.action.show_hidden_proxy_groups"
                                : "ui.action.hide_hidden_proxy_groups"))

                    self.compactTopIcon(
                        "gauge",
                        label: tr("ui.action.test_latency"),
                        toneOverride: nativeTeal)
                    {
                        await appViewModel.refreshAllGroupLatencies(includeHiddenGroups: !hideHiddenProxyGroups)
                    }
                    .help(tr("ui.action.test_latency"))
                }
            }

            if groups.isEmpty {
                SheetNote(text: tr("ui.empty.proxy_groups")).padding(.vertical, T.space8)
            } else {
                VStack(spacing: T.space2) {
                    ForEach(groups, id: \.name) { group in
                        self.proxyGroupInlineRow(group)
                    }
                }
            }
        }
        .appSectionCard()
    }

    func proxyGroupInlineRow(_ group: ProxyGroup) -> some View {
        let currentNode = group.now ?? tr("ui.common.na")
        let delaySamples = appViewModel.delaySamples(group: group.name, node: currentNode, fallbackToGroupHistory: true)
        let delayText = appViewModel.delayText(group: group.name, node: currentNode, fallbackToGroupHistory: true)
        let iconURL = self.proxyGroupIconURL(group)
        let hovered = hoveredProxyGroupName == group.name
        let focused = focusedProxyGroupName == group.name
        let testing = proxyStore.groupLatencyLoading.contains(group.name)
        let revealed = hovered || focused || testing

        return HStack(spacing: T.space4) {
            AttachedPopoverMenu(width: 320, allowsKeyFocus: true, embedsScrollView: false) { _ in
                GeometryReader { geo in
                    let columns = self.proxyGroupMainColumnWidths(totalWidth: geo.size.width)
                    HStack(spacing: T.space6) {
                        Group {
                            if let iconURL {
                                self.proxyGroupLeadingIcon(iconURL)
                            } else {
                                Image(systemName: "point.3.connected.trianglepath.dotted")
                                    .font(.app(size: T.FontSize.callout)).foregroundStyle(self.nativeIndigo)
                            }
                        }
                        .frame(width: 18).accessibilityHidden(true)
                        Text(group.name)
                            .font(.app(size: T.FontSize.body, weight: .semibold))
                            .foregroundStyle(nativePrimaryLabel).lineLimit(1).truncationMode(.tail)
                            .frame(width: columns.name, alignment: .leading)
                        Text(currentNode)
                            .font(.app(size: T.FontSize.subheadline)).foregroundStyle(.secondary)
                            .lineLimit(1).truncationMode(.middle)
                            .frame(width: columns.current, alignment: .trailing)
                        self.delayBadge(samples: delaySamples, fallbackText: delayText, showsHistory: showLatencyHistory)
                            .frame(width: columns.delay, alignment: .trailing)
                            .overlay(alignment: .bottomTrailing) {
                                LatencyAgeView(sample: appViewModel.latencySamples(group: group.name, node: currentNode, fallbackToGroupHistory: true).last,
                                               language: language, interval: group.interval)
                                    .fixedSize(horizontal: true, vertical: false)
                                    .offset(y: 12).opacity(revealed ? 1 : 0).accessibilityHidden(!revealed)
                            }
                    }
                    .frame(maxHeight: .infinity, alignment: .center)
                }
                .frame(height: 40)
                .contentShape(Rectangle())
                .help(group.name + "\n" + currentNode + " · " + delayText)
            } content: { dismiss in
                let nodes = sortGroupNodesByLatency ? self.sortedGroupNodes(group) : self.defaultGroupNodes(group)
                let folded = appViewModel.foldedNodes(in: group)
                ProxyGroupPopoverBody(
                    nodes: nodes,
                    folded: folded,
                    selectedNode: group.now,
                    typeForNode: { proxyStore.proxyNodeTypes[$0] },
                    searchPlaceholder: tr("ui.groups.search_nodes"),
                    clearSearchLabel: tr("ui.action.clear_search"),
                    resetFiltersTitle: tr("ui.action.reset_filters"),
                    timeoutsTitle: { tr("ui.groups.timeouts", $0) },
                    emptyText: tr("ui.common.na"),
                    noMatchText: tr("ui.empty.nodes.no_match"),
                    header: {
                        self.popoverHeader(name: group.name, count: group.all.count) {
                            if let iconURL {
                                // The attached menu has its own hosting controller and needs the icon environment.
                                self.proxyGroupLeadingIcon(iconURL)
                                    .environmentObject(self.appViewModel)
                                    .environment(\.proxyGroupIconCache, self.appViewModel.proxyGroupIconCache)
                            }
                        } trailing: {
                            HStack(spacing: T.space2) {
                                if self.canEditProxyGroup(named: group.name) {
                                    self.compactIconButton(
                                        symbol: "pencil",
                                        label: tr("ui.groups.edit"),
                                        tint: nativeInfo.opacity(T.Opacity.solid),
                                        size: T.compactRowHeight,
                                        fontSize: T.FontSize.callout)
                                    {
                                        dismiss()
                                        appViewModel.openGroupEditor(group.name)
                                    }
                                }
                                self.compactIconButton(
                                    symbol: "info.circle",
                                    label: tr("ui.diagnostics.group_details"),
                                    tint: nativeInfo.opacity(T.Opacity.solid),
                                    size: T.compactRowHeight,
                                    fontSize: T.FontSize.callout)
                                {
                                    dismiss()
                                    self.appViewModel.proxyGroupDetailName = group.name
                                }
                                self.providerActionButton(.healthcheck, isLoading: testing, size: T.compactRowHeight) {
                                    await appViewModel.refreshGroupLatency(group)
                                }
                            }
                        }
                        SheetNote(text: tr("ui.diagnostics.popover_note"))
                            .padding(.horizontal, T.space4).padding(.bottom, T.space6)
                    },
                    row: { node in
                        let samples = appViewModel.delaySamples(group: group.name, node: node)
                        let summary = appViewModel.resolvedProxySelectionSummary(for: node)
                        ProxyGroupPopoverNodeItem(title: node, typeText: proxyStore.proxyNodeTypes[node].trimmedNonEmpty,
                                                  resolvedSelectionText: summary?.inlineText, selectionChainHelpText: summary?.fullChainText,
                                                  delayText: appViewModel.delayText(group: group.name, node: node),
                                                  delaySamples: samples,
                                                  latestSample: appViewModel.latencySamples(group: group.name, node: node).last,
                                                  language: language, isTesting: appViewModel.isProxyLatencyTesting(group: group.name, node: node),
                                                  selected: node == group.now, testLatencyLabel: tr("ui.action.test_latency"),
                                                  onTestLatency: { await appViewModel.refreshProxyLatency(group: group.name, node: node) },
                                                  action: {
                                                      dismiss()
                                                      Task { await appViewModel.switchProxy(group: group.name, target: node) }
                                                  })
                    })
            }
            .focused($focusedProxyGroupName, equals: group.name)
            .accessibilityAction(named: Text(tr("ui.action.test_latency"))) {
                Task { await appViewModel.refreshGroupLatency(group) }
            }
            .nativeContextMenu {
                self.proxyGroupRowContextMenu(for: group)
            }
            self.compactAsyncIconButton(symbol: "gauge", label: tr("ui.action.test_latency"), tint: nativeTeal,
                                        isLoading: testing, size: 22, fontSize: T.FontSize.callout, isRevealed: revealed) {
                await appViewModel.refreshGroupLatency(group)
            }
        }
        .padding(.horizontal, T.space4)
        .background(nativeHoverRowBackground(hovered || focused))
        .onHover { hoveredProxyGroupName = self.nextHovered(current: hoveredProxyGroupName, target: group.name, isHovering: $0) }
    }

    private func canEditProxyGroup(named groupName: String) -> Bool {
        appViewModel.canStartProxyProviderEdit
            && appViewModel.nativeProvidersMatchRunningConfig
            && appViewModel.nativeProxyProviderDocument?.groups.contains(where: { $0.name == groupName }) == true
    }

    private func proxyGroupRowContextMenu(for group: ProxyGroup) -> [CompactMenuItem] {
        let model = self.appViewModel
        var items: [CompactMenuItem] = [
            .action(tr("ui.action.test_latency"), symbol: "gauge") {
                Task { await model.refreshGroupLatency(group) }
            },
            .action(tr("ui.batch_unlock.menu_action"), symbol: "sparkles") {
                model.batchUnlockSource = .group(group.name)
            },
            .action(tr("ui.diagnostics.group_details"), symbol: "info.circle") {
                model.proxyGroupDetailName = group.name
            },
        ]
        if self.canEditProxyGroup(named: group.name) {
            items.append(.action(tr("ui.groups.edit"), symbol: "pencil") {
                model.openGroupEditor(group.name)
            })
        }
        return items
    }

    private func proxyGroupMainColumnWidths(totalWidth: CGFloat) -> (name: CGFloat, current: CGFloat, delay: CGFloat) {
        let available = max(0, totalWidth - 18 - T.space6 * 3)
        let delay = min(available, showLatencyHistory ? 78 : 60)
        let name = floor((available - delay) * 0.46)
        return (name, max(0, available - delay - name), delay)
    }

    func proxyGroupLeadingIcon(_ iconURL: URL) -> some View {
        ProxyGroupIconView(url: iconURL)
            .frame(
                width: T.rowLeadingIcon,
                height: T.rowLeadingIcon,
                alignment: .center)
    }

    func proxyGroupIconURL(_ group: ProxyGroup) -> URL? {
        guard let icon = group.icon else { return nil }
        return URL(string: icon)
    }

    func nodesSectionHeader(_ title: String, symbol: String, count: String? = nil,
                            @ViewBuilder trailing: @escaping () -> some View = { EmptyView() }) -> some View {
        AppSectionHeader(title, symbol: symbol, count: count, trailing: trailing)
    }

    func popoverHeader(
        name: String,
        count: Int,
        @ViewBuilder leading: () -> some View = { EmptyView() },
        @ViewBuilder trailing: () -> some View = { EmptyView() }) -> some View
    {
        VStack(spacing: 0) {
            HStack(spacing: T.space1) {
                leading()

                Text(name)
                    .font(.app(size: T.FontSize.body, weight: .semibold))
                    .foregroundStyle(nativePrimaryLabel)
                    .lineLimit(1)

                Text("\(count)")
                    .font(.app(size: T.FontSize.caption, weight: .medium))
                    .foregroundStyle(nativeSecondaryLabel)
                    .padding(.horizontal, T.space4)
                    .padding(.vertical, T.space1)
                    .background(nativeBadgeCapsule())

                Spacer(minLength: 0)

                trailing()
            }
            .padding(.horizontal, T.space4)
            .padding(.bottom, T.space2)

            Divider()
                .overlay(nativeSeparator)
                .padding(.bottom, T.space1)
        }
    }

    func orderedUniqueNames(_ names: [String]) -> [String] {
        var seen: Set<String> = []
        var ordered: [String] = []
        ordered.reserveCapacity(names.count)
        for name in names where !name.isEmpty {
            if seen.insert(name).inserted {
                ordered.append(name)
            }
        }
        return ordered
    }

    func sortedGroupNodes(_ group: ProxyGroup) -> [String] {
        self.sortedNodes(names: group.all, latencyForNode: { appViewModel.delayValue(group: group.name, node: $0) })
    }

    func defaultGroupNodes(_ group: ProxyGroup) -> [String] {
        self.orderedUniqueNames(group.all)
    }

    private func sortedNodes(names: [String], latencyForNode: (String) -> Int?) -> [String] {
        let unique = self.orderedUniqueNames(names)
        let sorted = unique.sorted { lhs, rhs in
            let cmp = self.compareLatency(lhs: latencyForNode(lhs), rhs: latencyForNode(rhs), ascending: true)
            if cmp != .orderedSame {
                return cmp == .orderedAscending
            }
            return lhs.localizedStandardCompare(rhs) == .orderedAscending
        }
        return sorted
    }
}

struct ProxyGroupPopoverBody<Header: View, Row: View>: View {
    let nodes: [String]
    let folded: Set<String>
    let selectedNode: String?
    let typeForNode: (String) -> String?
    let searchPlaceholder: String
    let clearSearchLabel: String
    let resetFiltersTitle: String
    let timeoutsTitle: (Int) -> String
    let emptyText: String
    let noMatchText: String
    @ViewBuilder let header: () -> Header
    @ViewBuilder let row: (String) -> Row

    @State private var searchText = ""
    @State private var didInitialScroll = false

    private var showsSearchBar: Bool {
        self.nodes.count > FoldableNodesList<Row>.searchThreshold || !self.searchText.isEmpty
    }

    var body: some View {
        let query = self.searchText.trimmed
        let isSearching = !query.isEmpty
        let filteredNodes = FoldableNodesList<Row>.filteredNodes(
            nodes: self.nodes,
            query: query,
            typeForNode: self.typeForNode)
        let effectiveFolded = isSearching ? Set<String>() : self.folded

        VStack(alignment: .leading, spacing: 0) {
            self.header()

            if self.showsSearchBar {
                self.filterTextField(
                    self.searchPlaceholder,
                    text: self.$searchText,
                    clearLabel: self.clearSearchLabel)
                    .padding(.horizontal, T.space4)
                    .padding(.bottom, T.space6)
            }

            ScrollViewReader { proxy in
                ScrollView(.vertical) {
                    if filteredNodes.isEmpty, isSearching {
                        HStack(spacing: T.space8) {
                            Text(self.noMatchText)
                                .font(.app(size: T.FontSize.caption, weight: .regular))
                                .foregroundStyle(self.nativeSecondaryLabel)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            Button(self.resetFiltersTitle) {
                                self.searchText = ""
                            }
                            .appBorderedButtonStyle()
                            .controlSize(.small)
                        }
                        .padding(.horizontal, T.space6)
                        .padding(.vertical, T.space8)
                    } else {
                        let visibleFolded = effectiveFolded.intersection(filteredNodes)
                        FoldableNodesList(
                            nodes: filteredNodes,
                            folded: visibleFolded,
                            title: self.timeoutsTitle(visibleFolded.count),
                            emptyText: self.emptyText,
                            row: self.row)
                    }
                }
                .scrollIndicators(.hidden)
                .onAppear {
                    guard !self.didInitialScroll,
                          let selectedNode = self.selectedNode,
                          filteredNodes.contains(selectedNode),
                          !effectiveFolded.contains(selectedNode)
                    else { return }
                    self.didInitialScroll = true
                    DispatchQueue.main.async {
                        proxy.scrollTo(selectedNode, anchor: .center)
                    }
                }
            }
        }
    }
}

struct FoldableNodesList<Row: View>: View {
    static var searchThreshold: Int { 12 }

    let nodes: [String]
    let folded: Set<String>
    let title: String
    let emptyText: String
    let row: (String) -> Row

    @State private var frozenNodes: [String]
    @State private var expanded = false

    static func filteredNodes(
        nodes: [String],
        query: String,
        typeForNode: (String) -> String?) -> [String]
    {
        let trimmed = query.trimmed
        guard !trimmed.isEmpty else { return nodes }
        return nodes.filter { node in
            if node.localizedStandardContains(trimmed) { return true }
            if let type = typeForNode(node)?.trimmedNonEmpty, type.localizedStandardContains(trimmed) {
                return true
            }
            return false
        }
    }

    init(nodes: [String], folded: Set<String>, title: String, emptyText: String, @ViewBuilder row: @escaping (String) -> Row) {
        self.nodes = nodes
        self.folded = folded
        self.title = title
        self.emptyText = emptyText
        self.row = row
        self._frozenNodes = State(initialValue: nodes)
    }

    var body: some View {
        let available = Set(self.nodes)
        let retained = self.frozenNodes.filter(available.contains)
        let known = Set(retained)
        let current = retained + self.nodes.filter { !known.contains($0) }
        let (visibleNodes, foldedNodes) = current.reduce(into: ([String](), [String]())) { lists, node in
            if self.folded.contains(node) {
                lists.1.append(node)
            } else {
                lists.0.append(node)
            }
        }
        if current.isEmpty {
            Text(self.emptyText)
                .font(.app(size: T.FontSize.caption, weight: .regular))
                .foregroundStyle(self.nativeSecondaryLabel)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, T.space6)
                .padding(.vertical, T.space4)
        } else {
            LazyVStack(spacing: 0) {
                ForEach(visibleNodes, id: \.self) { node in
                    self.row(node).id(node)
                }
                if !folded.isEmpty {
                    DisclosureGroup(title, isExpanded: $expanded) {
                        ForEach(foldedNodes, id: \.self) { node in
                            self.row(node).id(node)
                        }
                    }.padding(.vertical, 4)
                }
            }
        }
    }
}

struct ProxyGroupPopoverNodeItem: View {
    let title: String
    let typeText: String?
    var resolvedSelectionText: String? = nil
    var selectionChainHelpText: String? = nil
    let delayText: String
    let delaySamples: [Int]
    let latestSample: ProxyLatencySample?
    let language: AppLanguage
    let isTesting: Bool
    let selected: Bool
    let testLatencyLabel: String
    let onTestLatency: () async -> Void
    let action: () -> Void

    @State private var isHovered = false
    @FocusState private var isFocused: Bool
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOverEnabled
    @AppStorage("clashbar.proxy.group.show_latency_history") private var showLatencyHistory = false

    private static let indicatorWidth: CGFloat = 12

    var body: some View {
        if let resolvedSelectionText {
            let chain = self.selectionChainHelpText ?? "\(self.title) → \(resolvedSelectionText)"
            let details = [self.typeText, self.delayText].compactMap { $0 }.joined(separator: " · ")
            self.row(height: 46) {
                Button(action: self.action) {
                    VStack(alignment: .leading, spacing: T.space2) {
                        HStack(spacing: T.space6) {
                            self.selectionIndicator
                            self.nodeTitle
                            if let typeText { SemanticTag(text: typeText, tint: self.nativeTeal).fixedSize() }
                            Spacer(minLength: 0)
                        }
                        Text(verbatim: "↳ \(resolvedSelectionText)")
                            .font(.app(size: T.FontSize.caption, weight: .regular))
                            .foregroundStyle(self.selected ? self.nativeAccent : self.nativeSecondaryLabel)
                            .lineLimit(1).truncationMode(.middle)
                            .padding(.leading, Self.indicatorWidth + T.space6)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading).contentShape(Rectangle())
                }
                .accessibilityLabel(self.title)
                .accessibilityValue(L10n.t("ui.groups.selection_and_latency", language: self.language, resolvedSelectionText, self.delayText))
            }
            .help(chain + "\n" + details)
        } else {
            self.row(height: 40) {
                Button(action: self.action) {
                    HStack(spacing: T.space6) {
                        self.selectionIndicator
                        self.nodeTitle
                        Spacer(minLength: 0)
                        if let typeText { SemanticTag(text: typeText, tint: self.nativeTeal) }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
                }
            }
        }
    }

    private var selectionIndicator: some View {
        Image(systemName: self.selected ? "checkmark.circle.fill" : "circle")
            .foregroundStyle(self.selected ? self.nativeAccent : self.nativeSecondaryLabel)
            .font(.app(size: T.FontSize.caption)).frame(width: Self.indicatorWidth).accessibilityHidden(true)
    }

    private var nodeTitle: some View {
        Text(self.title)
            .font(.app(size: T.FontSize.callout, weight: self.selected ? .semibold : .regular))
            .foregroundStyle(self.nativePrimaryLabel).lineLimit(1).truncationMode(.middle)
    }

    private func row(height: CGFloat, @ViewBuilder selection: () -> some View) -> some View {
        let revealed = self.isHovered || self.isFocused
        let badge = self.delayBadge(samples: self.delaySamples, fallbackText: self.delayText, showsHistory: self.showLatencyHistory)
        let age = LatencyAgeView(sample: self.latestSample, language: self.language)
            .fixedSize(horizontal: true, vertical: false)
            .offset(y: 12).opacity(revealed || self.isTesting ? 1 : 0)
            .accessibilityHidden(!revealed && !self.isTesting)
        return HStack(spacing: T.space6) {
            selection()
                .buttonStyle(.plain).focused(self.$isFocused)
                .accessibilityAddTraits(self.selected ? .isSelected : [])
            if self.resolvedSelectionText != nil {
                ZStack(alignment: .bottomTrailing) { badge; age }.fixedSize()
            } else {
                badge.overlay(alignment: .bottomTrailing) { age }
            }
            self.compactAsyncIconButton(symbol: "gauge", label: self.testLatencyLabel, tint: self.nativeTeal,
                                        isLoading: self.isTesting, size: 20, fontSize: T.FontSize.caption,
                                        isRevealed: revealed || (self.resolvedSelectionText != nil && self.voiceOverEnabled), action: self.onTestLatency)
        }
        .padding(.horizontal, T.space6).frame(height: height)
        .background((self.selected ? self.nativeAccent.opacity(0.10) : self.isHovered ? Color.primary.opacity(0.04) : .clear),
                    in: RoundedRectangle(cornerRadius: T.cornerRadius, style: .continuous))
        .onHover { self.isHovered = $0 }
    }
}

extension View {
    fileprivate func delayBadge(samples: [Int], fallbackText: String, showsHistory: Bool) -> some View {
        HStack(spacing: T.space4) {
            if showsHistory { LatencySignalBars(samples: samples, showsHistory: true) }
            LatencyPillBadge(value: samples.last, text: fallbackText)
        }
    }
}

private struct LatencySignalBars: View {
    let samples: [Int]
    let showsHistory: Bool

    private static let barCount = ProxyDelayHistory.limit
    private static let barWidth: CGFloat = 2
    private static let barSpacing: CGFloat = 1.5
    private static let heights: [CGFloat] = [4, 7, 10, 13]

    private var firstVisibleIndex: Int {
        self.showsHistory ? 0 : Self.barCount - 1
    }

    var body: some View {
        HStack(alignment: .bottom, spacing: Self.barSpacing) {
            ForEach(self.firstVisibleIndex..<Self.barCount, id: \.self) { index in
                RoundedRectangle(cornerRadius: 0.75, style: .continuous)
                    .fill(self.barColor(at: index))
                    .frame(width: Self.barWidth, height: Self.heights[index])
            }
        }
        .frame(height: Self.heights.last, alignment: .bottom)
        .accessibilityHidden(true)
    }

    private func barColor(at index: Int) -> Color {
        let offset = Self.barCount - self.samples.count
        let sampleIndex = index - offset
        guard sampleIndex >= 0, sampleIndex < self.samples.count else {
            return Color(nsColor: .quaternaryLabelColor).opacity(0.35)
        }
        return self.latencyColor(self.samples[sampleIndex])
    }
}
