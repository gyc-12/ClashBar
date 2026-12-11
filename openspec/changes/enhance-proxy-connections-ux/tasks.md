## 1. Investigation

- [x] 1.1 同步 CodeGraph，检查节点切换、连接快照、菜单及两处节点列表的调用关系。

## 2. Implementation

- [x] 2.1 接入自动断开偏好、同组筛选和静默错误处理。
- [x] 2.2 实现完整快照差分、历史与基线重置、连接分段和批量操作。
- [x] 2.3 增强菜单栏复制命令和手动组快切。
- [x] 2.4 接入原生中转字段、共用节点筛选、链式标签以及中英文本。

## 3. Verification

- [x] 3.1 使用隔离测试验证四项功能、快照边界、会话切换和失败路径。
- [x] 3.2 依次运行 `make graph`、`swift build`、`swift test`、`make spec-check`、`git diff --check`。

## Changed Files

| 目录 | 文件 |
| --- | --- |
| `Sources/ClashBar/Models` | `Connection.swift`、`Proxy.swift` |
| `Sources/ClashBar/Services` | `MihomoAPIService.swift`、`NativeProxyProviderService.swift`、`StreamCoordinator.swift` |
| `Sources/ClashBar/ViewModels` | `AppViewModel.swift`、`AppViewModel+Initialization.swift`、`AppViewModel+Lifecycle.swift`、`AppViewModel+Persistence.swift`、`AppViewModel+Polling.swift`、`AppViewModel+Proxy.swift`、`AppViewModel+RemoteMachine.swift`、`AppViewModel+Streams.swift`、`ConnectionsViewModel.swift`、`ProxyNodeFilter.swift` |
| `Sources/ClashBar/ViewModels/Stores` | `ConnectionsStore.swift`、`ProxyStore.swift` |
| `Sources/ClashBar/Views/MenuBar` | `ConnectionDetailView.swift`、`ConnectionsTabView.swift`、`ProxyProvidersAndGroupsView.swift`、`RoutingDiagnosticsViews.swift`、`SystemTabView.swift`、`Root/MenuBarRootView.swift` |
| `Sources/ClashBar/Views/StatusBar` | `StatusItemController.swift` |
| `Sources/ClashBar/Resources/Localization` | `en.lproj/Localizable.strings`、`zh-Hans.lproj/Localizable.strings` |
| `Tests/ClashBarTests` | `MemoryFootprintTests.swift`、`NativePanelPresentationTests.swift`、`NativePanelVisualTests.swift`、`NativeRuleViewModelTests.swift`、`ProxyConnectionsUXTests.swift`、`RoutingDiagnosticsTests.swift`、`TrafficStatisticsTests.swift` |
| `openspec/changes/enhance-proxy-connections-ux` | `proposal.md`、`design.md`、`specs/proxy-connections-ux/spec.md`、`tasks.md` |
