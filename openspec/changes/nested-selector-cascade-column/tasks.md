## 1. Implementation

- [x] 1.1 在 `PanelGeometry.swift` 新增同侧锁定与 `AttachedCascadeLayout` 宽度/退化决策纯函数，并在 `AttachedPopoverMenu.swift` 支持动态宽度与贴附上下文传递。
- [x] 1.2 在 `ProxyProvidersAndGroupsView.swift` 实现嵌套手动策略组（`Selector`）识别、防循环/深度限制、Finder 分栏式双列与窄屏单列钻入交互。
- [x] 1.3 补充 `zh-Hans` 与 `en` 双语本地化文案。

## 2. Verification

- [x] 2.1 补充单元测试覆盖分栏宽度与左右侧定位、窄屏退化、嵌套 `Selector` 过滤与防循环/深度校验。
- [x] 2.2 更新 `make graph` 并运行 `swift build`、`swift test`、`make spec-check` 与 `git diff --check`。
