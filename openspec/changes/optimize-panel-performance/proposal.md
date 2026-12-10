## Why

大策略组、万条分流规则与批量解锁结果会产生重复行构建、分类、规则关联及 YAML 解析。鼠标悬停和策略选择也会放大主线程重算。

## What Changes

- 节点、分组规则和批量解锁结果使用懒加载列表，保持选择定位与折叠行为。
- 规则展示和运行态对应关系使用 revision 与运行状态、激活路径组成的缓存键。
- 行内持有悬停状态，规则搜索逐字段匹配，类型计数每条规则分类一次。
- 策略选择器接收参数，行内弹窗快照只包含目标、文档 revision 与配置路径。
- 按原生文档懒缓存测速配置，按应用路径缓存图标。

## Capabilities

### New Capabilities

- `panel-performance` 覆盖长列表与精确缓存的行为约束。

### Modified Capabilities

无。

## Impact

改动集中于用户指定的 SwiftUI 热点、相关 ViewModel、ProxyStore 与针对性单测。原生文件持久化继续经过已有事务、冲突检查和备份流程。
