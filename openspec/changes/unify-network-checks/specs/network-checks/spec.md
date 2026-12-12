## ADDED Requirements

### Requirement: Shared network checks sheet
系统 SHALL 在策略组标题栏测速按钮旁提供网络检测入口，并将两种检测放在同一窗口。

#### Scenario: Open current network
- **WHEN** 用户点击听诊器按钮
- **THEN** 默认显示「当前网络」，保留出口、地区、站点和域名排查，更多菜单不再重复提供入口

#### Scenario: Open batch checks in context
- **WHEN** 用户从策略组右键或代理提供商操作菜单选择批量解锁检测
- **THEN** 直接显示「批量解锁」，预选来源并保留本地核心限制

### Requirement: Preserve checks across tabs
系统 SHALL 在切换分段时保留已展示的检测结果和进行中的检测。

#### Scenario: Switch back during a run
- **WHEN** 用户批测期间切换到当前网络再返回
- **THEN** 批测继续更新，已选范围和筛选条件保持不变

#### Scenario: End the sheet session
- **WHEN** 用户关闭窗口或清理代理会话
- **THEN** 即使批测页不可见也取消对应任务并清理临时核心

### Requirement: Find nodes for restricted services
系统 SHALL 允许用户从 AI 地区受限结果进入对应服务的批量解锁页。

#### Scenario: Preselect the service
- **WHEN** 用户从受限的 Gemini、ChatGPT 或 Claude 行选择查找可用节点
- **THEN** 预选对应检测目标，Gemini 使用联合模式，不自动发起检测或切换节点

#### Scenario: Protect an active check
- **WHEN** 正在批测另一个服务
- **THEN** 禁用会改变目标的快捷操作，仍可切页查看进度
