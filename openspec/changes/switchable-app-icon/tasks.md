## 1. OpenSpec 与图标资源
- [x] 1.1 创建 `switchable-app-icon` OpenSpec 文档
- [x] 1.2 替换默认 `BrandLogo.imageset/logo.png` 为 A1 钛金石墨黑（1024×1024），新增 A2–A6 五套 `AppIcon*.imageset` 资源
- [x] 1.3 统一替换菜单栏三态模板图标（`BrandRun` / `BrandSleep` / `BrandTun`）为与新猫头一致的 M1 轮廓样式

## 2. 运行时图标切换与持久化
- [x] 2.1 新增 `AppIconVariant` 枚举并扩展 `BrandIcon` 支持按配色加载与缓存
- [x] 2.2 在 `AppViewModel`、`AppViewModel+Persistence`、`AppViewModel+Lifecycle` 与 `AppDelegate` 接入 `appIconVariant` 持久化、运行态图标更新与 `.app` 包图标同步

## 3. 设置页选择器、联动展示与双语文案
- [x] 3.1 在 `MenuBarHeaderView` 与 `StatusItemController` 接入当前已选图标实时联动
- [x] 3.2 在 `SystemTabView` 基础设置卡片新增直观的 6 图标横向选择器，并同步维护 `zh-Hans` / `en` 本地化文案

## 4. 测试、CodeGraph 与本地打包验证
- [x] 4.1 补充 `AppIconVariant` 资源加载、持久化、回退及呈现测试
- [x] 4.2 运行 `make graph`、`swift build`、`swift test`、`make spec-check`、`git diff --check`
- [x] 4.3 运行 `preprocess` 重新生成新 `.icns` 并构建校验本地 Apple Silicon DMG（`BUILD_NUMBER=244`）
