## ADDED Requirements

### Requirement: Built-in A1-A6 macOS app icon colorways with runtime switching
应用 SHALL 内置 A1–A6 六套 3D 瓷釉白猫 macOS 应用图标配色（默认 A1 钛金石墨黑），支持持久化用户选择，并在启动与切换时同步更新运行态应用图标、菜单栏弹窗顶栏图标与状态栏横幅图标。

#### Scenario: Switch app icon in System Settings
- **WHEN** 用户在系统设置页「应用图标」选择器中点击 A1–A6 中的任一图标
- **THEN** 偏好立即持久化至 `UserDefaults`，`AppViewModel.appIconVariant` 更新，面板顶栏品牌图标、状态栏横幅图标与 `NSApp.applicationIconImage` 即时切换为对应配色

#### Scenario: Restore persisted icon variant on relaunch
- **WHEN** 应用重新启动且 `UserDefaults` 已保存合法的图标配色键
- **THEN** 应用自动加载并应用该配色，若键缺失或无效则安全回退到默认 A1 钛金石墨黑

#### Scenario: All six icon variants resolve valid images
- **WHEN** 代码按 `AppIconVariant.allCases` 加载全部 6 套图标资源
- **THEN** 每一套均能成功解析为非空 `NSImage`，且无需依赖任何外部网络资源

#### Scenario: Finder bundle icon sync stays safe outside writable app bundles
- **WHEN** 在单元测试环境或只读目录中切换图标
- **THEN** 跳过 `NSWorkspace.shared.setIcon` 磁盘写入，不抛出异常也不修改测试宿主文件
