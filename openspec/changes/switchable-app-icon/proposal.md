## Why

原版应用图标缺少标准 macOS 圆角矩形（Squircle）底框，在浅色壁纸和访达中辨识度弱；同时不同用户偏好不同桌面风格（深色极客、苹果原生银白、莫兰迪青绿、灰蓝、暖杏或赤陶橙）。因此需要将默认应用图标升级为 3D 瓷釉白猫 macOS Squircle 图标，并在设置页提供 A1–A6 六套配色的随心实时切换能力。

## What Changes

- **升级默认应用图标并内置 6 套配色**：将 `BrandLogo.imageset/logo.png` 升级为 A1 钛金石墨黑（1024×1024 透明 macOS Squircle，作为默认 `.icns` 源图），并新增 A2 陶瓷银白、A3 鼠尾草青、A4 雾霾石板蓝、A5 暖陶奶油杏、A6 落日赤陶橙 5 套 `Assets.xcassets` 图标资源。
- **运行时应用图标切换与持久化**：新增 `AppIconVariant` 枚举（A1–A6），通过 `UserDefaults` 持久化用户选择；切换或启动时同步更新 `NSApp.applicationIconImage`、菜单栏弹窗顶栏图标、状态栏横幅图标，并在可写的 `.app` 包环境下调用 `NSWorkspace.shared.setIcon(_:forFile:options:)` 同步访达 / 应用程序目录中的 `.app` 图标。
- **系统设置可视化图标选择器**：在系统设置页「基础设置」卡片中新增直观的 6 图标横向预览选择器（36pt 真实图标缩略 + 选中高光框 + 当前配色名称），单次点击即刻生效，同时维护 `zh-Hans` 与 `en` 双语文案与回归测试。

## Capabilities

### New Capabilities
- `switchable-app-icon`: 内置 A1–A6 六套 3D 瓷釉白猫 macOS 应用图标配色，支持设置页可视化即时切换、持久化恢复及运行态与 `.app` 包图标同步。

## Impact

涉及应用图标资源（`Assets.xcassets`）、`BrandIcon`、`AppViewModel` 持久化与生命周期、`AppDelegate`、`MenuBarHeaderView`、`StatusItemController`、`SystemTabView`、中英文文案及测试；不修改用户原生 mihomo 配置文件，不影响配置脱离 App 运行。
