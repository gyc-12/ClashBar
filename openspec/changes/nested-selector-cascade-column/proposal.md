## Why

当外层策略组（如 `PROXY`）包含嵌套的手动选择策略组（如 `JP-手动`）且该子组当前节点超时时，用户需要先关闭外层弹窗，再回到左侧主列表找到子组重新展开才能换节点，操作链路冗长。

## What Changes

- 在代理组附着弹窗中，为嵌套的手动选择策略组（`Selector`）提供行尾展开提示与二级选择列。
- 采用同弹窗 Finder 分栏式横向双列布局：悬停手动子组或点击行尾展开按钮时，在当前附着弹窗内沿外侧方向展开二级节点列；屏幕同侧空间不足时自动退化为带返回按钮的单列钻入视图。
- 在二级列中可直接搜索、按协议或「仅可用」筛选、测速并切换该手动子组的节点，仅修改该手动子组并保持弹窗打开，不改动外层策略组选择；限制最大展开深度为二级并防止循环嵌套。

## Capabilities

### New Capabilities
- `nested-selector-cascade`: 代理组附着弹窗内嵌套手动策略组的 Finder 分栏式二级节点选择列。

### Modified Capabilities
- 无。

## Impact

- 涉及 `Sources/ClashBar/Core/Utils/PanelGeometry.swift`、`Sources/ClashBar/Core/UI/Components/AttachedPopoverMenu.swift`、`Sources/ClashBar/Views/MenuBar/ProxyProvidersAndGroupsView.swift`、双语本地化资源及单元测试。
- 纯运行态交互与视图层增强，不改变原生 mihomo YAML 配置格式。
