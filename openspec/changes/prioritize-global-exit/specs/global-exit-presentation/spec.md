## ADDED Requirements

### Requirement: 全局出口首屏可见

应用 SHALL 在全局模式优先展示可见的 GLOBAL 与其当前选择链，不重复展示同一策略组。

#### Scenario: 选中嵌套组
- **WHEN** 全局模式下 GLOBAL 选择自动选择组，后者当前选择东京 02
- **THEN** 首屏提供商列表之前显示 GLOBAL 和「自动选择 › 东京 02」，保留原有选择与测速操作

#### Scenario: 无法确定全局出口
- **WHEN** GLOBAL 缺失、按设置隐藏、选择不完整或存在循环
- **THEN** 不虚构末端节点，其他策略组仍按原顺序可用

#### Scenario: 非全局模式
- **WHEN** 用户切到规则或直连模式
- **THEN** 不展示单一全局出口，保留原有策略组与快捷菜单行为

### Requirement: 快捷菜单保留全局入口

应用 SHALL 在全局模式将符合原有条件的 GLOBAL 放在最多六个手动策略组中的首位。

#### Scenario: 超过六个可选组
- **WHEN** 排在 GLOBAL 前的可见非空 Selector 已有六个或更多
- **THEN** 右键菜单首项策略组为 GLOBAL，其余五项保留原顺序，子菜单仍使用原始名称和当前项勾选
