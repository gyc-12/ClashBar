## ADDED Requirements

### Requirement: Nested selector secondary column
代理组附着弹窗 SHALL 为包含的手动选择策略组（`Selector`）提供二级选择列，使用户无需关闭外层弹窗即可切换该手动子组的节点。

#### Scenario: Expand nested selector in same popover
- **WHEN** 用户在一级策略组弹窗中悬停停留于嵌套 `Selector` 子组行或点击其行尾展开按钮
- **THEN** 若同侧屏幕空间足够，当前附着弹窗 MUST 保持一级列紧贴主面板不变，并在外侧展开二级选择列（右侧贴附向右扩展，左侧贴附向左扩展）
- **AND** 若同侧空间不足以容纳双列，弹窗 MUST 退化为带返回按钮的单列钻入视图，不超出屏幕可见区域

#### Scenario: Switch node inside secondary column
- **WHEN** 用户在二级选择列中点击目标节点
- **THEN** 应用 MUST 仅切换该手动子组的选中节点，不修改外层策略组选择，且保持弹窗打开以展示最新选中状态

#### Scenario: Guard non-selector groups, cycles, and depth
- **WHEN** 一级弹窗中包含 `URLTest`、`Fallback` 等非 `Selector` 组，或存在自环/互相引用的策略组
- **THEN** 应用 MUST NOT 展开二级选择列，且展开层级 MUST 限制在最多二级
