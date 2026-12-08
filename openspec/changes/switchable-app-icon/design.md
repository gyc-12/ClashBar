## Context

ClashBar 的应用图标同时出现在三处：
1. `.app` 包与 `.dmg` 图标（构建阶段由 `Scripts/preprocess.sh` 从 `BrandLogo.imageset/logo.png` 生成 `ClashBar.icns`）。
2. 运行时 `NSApp.applicationIconImage`（应用切换器、弹窗提示与 Dock）。
3. 应用内界面：`MenuBarHeaderView` 左上角品牌图标与 `StatusItemController` 横幅图标。

## Goals / Non-Goals

**Goals**
- 将默认图标升级为符合 macOS HIG 比例的 3D 瓷釉白猫 Squircle（A1 钛金石墨黑），内置 A1–A6 共 6 套低饱和高质感配色。
- 在系统设置页提供直观可视化选择器，一键切换并实时刷新运行态图标与面板内品牌图标，重启 App 后自动恢复。
- 从可写 `.app` 包运行时，使用标准 macOS `NSWorkspace.shared.setIcon` 同步更新访达 / 应用程序目录中的 `.app` 图标；在只读挂载（如直接从 DMG 运行）或 `swift test` 环境下安全跳过，不报错。

**Non-Goals**
- 不修改状态栏顶部单色模板图标（`BrandRun` / `BrandSleep` / `BrandTun` 保持独立模板渲染）。
- 不将图标偏好写入 mihomo 原生 YAML 配置文件。

## Decisions

### 1. 原生文件、运行态与订阅覆盖更新的关系
- 图标偏好仅属于 App 本地外观设置，保存在 `UserDefaults`（键 `clashbar.ui.app_icon.variant`），与用户原生 mihomo YAML 配置及远程订阅更新完全隔离，不影响配置脱离 App 运行。

### 2. 资源布局与打包体积控制
- `A1`（`.obsidian`）复用 `BrandLogo.imageset/logo.png`（1024×1024），确保 `Scripts/preprocess.sh` 生成全分辨率 `.icns` 且避免重复资源。
- `A2`–`A6`（`.silver` / `.sage` / `.slate` / `.sand` / `.terracotta`）分别作为 512×512 优化 PNG 放入 `Assets.xcassets/AppIcon*.imageset/`，通过 `BrandIcon.image(for:)` 统一按 Asset 名称与路径兜底加载并缓存。

### 3. `.app` 图标同步安全边界
- 仅在 `Bundle.main.bundleURL.pathExtension.lowercased() == "app"` 且目标路径可写时，通过 `NSWorkspace.shared.setIcon(image, forFile: bundlePath, options: [])` 更新 `.app` 自定义图标（选回默认 `.obsidian` 时传入 `nil` 清除自定义图标，恢复内置 `.icns`）。测试与命令行运行环境完全不触碰文件系统。
