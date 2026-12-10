## ADDED Requirements

### Requirement: Long lists preserve existing interactions
界面 SHALL 对节点、分组规则及批量解锁结果使用懒加载列表，保持原有初始选中节点定位、超时折叠、策略分组展开及行内操作。

#### Scenario: Hover a single rule
- **WHEN** 用户将鼠标移入或移出规则行或策略组标题
- **THEN** 悬停状态由该行的子视图更新

### Requirement: Rule presentation cache tracks every mutable source
规则展示与运行态匹配 SHALL 在缓存命中时以固定数量字段核验，并复用已生成的数组。缓存 MUST 跟踪原生文档、ProxyStore 规则、远程目标、核心运行状态及激活路径的变化。

#### Scenario: Direct assignment changes runtime statistics
- **WHEN** 测试或运行态直接修改 ProxyStore 规则的统计字段
- **THEN** 展示读取获得最新统计，并继续核验原生规则对应关系

#### Scenario: Change the active file or running state
- **WHEN** 激活路径、核心运行状态或目标机器发生变化
- **THEN** 后续读取重新判断展示来源及统计关联资格

### Requirement: Policy selection retains conflict validation
策略选择 SHALL 快照所需目标和文档身份，并在保存时读取当前原生文档。保存 MUST 保留现有配置路径、原始条目和外部文件修改检查。

#### Scenario: Native document changes while a policy picker is open
- **WHEN** 用户选择目标前原生文档已被外部刷新为不同内容
- **THEN** 保存拒绝过期上下文

### Requirement: Diagnostics reuse parsed native settings
测速配置 SHALL 按当前原生文档懒缓存全部组设置，并保持 API 设置覆盖和运行态使用资格。应用图标 SHALL 按路径复用内存缓存。

#### Scenario: Check several groups in one document
- **WHEN** 多个组请求相同原生文档的测速设置
- **THEN** YAML 只在该文档首次符合使用资格的请求中解析一次

#### Scenario: Replace native document data
- **WHEN** 原生文档内容发生变化
- **THEN** 后续符合使用资格的请求解析新文档并返回新设置
