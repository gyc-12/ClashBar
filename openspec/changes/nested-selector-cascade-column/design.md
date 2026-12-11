## Context

ClashBar 的策略组节点列表通过 `AttachedPopoverMenu` 挂载在一个 `SideAttachedMenuPanel` 中，并由 `PanelAnchorContext.sideAttachedPlacement` 自动决定贴附在主面板右侧或左侧。原生配置文件定义策略组层级，运行态由 mihomo `/proxies` 提供各策略组类型与当前选中节点；订阅覆盖更新后，运行态策略组会同步刷新，二级展开状态需随之校验有效性。

## Goals / Non-Goals

- **Goals**:
  - 在外层策略组弹窗中聚焦嵌套 `Selector` 子组时，直接在同弹窗内展开二级节点选择列，避免跨窗缝隙误关。
  - 贴附在主面板右侧时二级列向右延展，贴附在主面板左侧时二级列向左延展，确保一级列始终紧贴主面板且位置不动。
  - 同侧可用宽度不足以容纳双列时，平滑退化为带返回头的单列钻入模式。
  - 仅修改目标手动子组的选中节点，保持弹窗打开以便即时观察一级列中的选中链路刷新。
- **Non-Goals**:
  - 不对 `URLTest`、`Fallback`、`LoadBalance` 等非手动策略组开放二级切换列。
  - 不支持三级及以上无限嵌套展开。
  - 不修改任何本地原生 YAML 文件，仅调用 mihomo 运行态切换接口。

## Decisions

- **锁定当前贴附侧并按可用宽度决策分栏**：弹窗已显示期间锁定 `attachmentSide`，避免展开二级列时弹窗跨过主面板跳到另一侧导致指针脱离。根据同侧可用宽度通过纯函数 `AttachedCascadeLayout.resolve(...)` 决策 `single`、`split` 或 `drillDown`。
- **操作语义分离**：左键点击嵌套 `Selector` 行主体仍切换外层策略组选中项；悬停停留（约 180ms）或点击行尾展开按钮展开二级列；在二级列中点击节点仅调用 `switchProxy(group: subGroup.name, target: node)` 且不关闭弹窗。
- **循环与深度防护**：通过纯函数 `NestedSelectorResolver.resolve(...)` 仅允许 `ancestors.count < 2`、非祖先、类型为 `Selector` 且包含可选节点的策略组展开，订阅更新或配置切换后若子组失效则自动收起二级列。

## Risks / Trade-offs

- 窄屏或主面板贴近屏幕边缘且双列宽度不足时，自动退化为单列钻入视图，虽无法同时对照两列，但保证了列表可读性与零溢出。
