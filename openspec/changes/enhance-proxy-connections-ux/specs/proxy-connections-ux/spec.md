## ADDED Requirements

### Requirement: Scoped automatic disconnect

面板 SHALL 持久化默认开启的自动断开偏好，并在切换成功后按操作范围清理连接。

#### Scenario: Change a selector with or without a stream snapshot

- **WHEN** 开关已开启且切换到该组的另一个节点成功
- **THEN** 使用当前流快照或一次实时 GET，逐个关闭 `chains` 含该完整组名的连接，保留其他组及无关直连

#### Scenario: Change mode or encounter a cleanup error

- **WHEN** 已开启自动断开的用户成功切换模式
- **THEN** 请求关闭全部连接，清理阶段的网络错误或连接已消失均保持切换成功；偏好关闭、重复选择或切换失败时跳过清理

### Requirement: Session-scoped closed connection history and bulk actions

连接页 SHALL 根据当前会话的完整快照记录最近 200 条已断开连接，并支持针对确定范围的批量操作。

#### Scenario: Observe, inspect and clear history

- **WHEN** 用户打开已断开分段
- **THEN** 按最近断开顺序展示最后摘要和关闭时间，支持搜索、协议筛选、排序、详情、复制与快捷分流，历史行仅提供适用操作
- **AND** 清空历史、停止核心、更换配置或控制器后重建基线，下一份快照仅用于建立起点

#### Scenario: Close filtered results, an application or a host

- **WHEN** 用户在活跃分段按搜索或协议筛选，或对含进程名或域名的行打开右键菜单
- **THEN** 仅向匹配的活跃连接 ID 发出关闭请求，包括展示上限以外的匹配项；无筛选时关闭全部沿用目标确认

### Requirement: Status item shortcuts

菜单栏 SHALL 根据终端代理地址与端口可用性提供复制操作，并按当前顺序显示最多六个可见且非空的 Selector 组。

#### Scenario: Select from a group submenu

- **WHEN** 用户右键打开菜单并展开手动组
- **THEN** 标题包含组名和可用的当前项，当前节点有勾选标记，选择成员使用完整原名执行常规切换

### Requirement: Node filters and dialer proxy

策略组弹窗与详情列表 SHALL 提供可用性和动态协议筛选，弹窗行 SHALL 标记有 `dialer-proxy` 的节点。

#### Scenario: Combine filters as measurements arrive

- **WHEN** 用户启用仅可用或选择协议
- **THEN** 已知超时和非正延迟隐藏，组内存在正延迟时仅显示正延迟；尚无正延迟时保留未测节点。至少两种协议类型才显示协议筛选条，策略组类型归为一类

#### Scenario: Resolve a dialer from the controller or local file

- **WHEN** 核心报告中转目标或本机原生配置在 `proxies` 或 `proxy-groups` 声明中转目标
- **THEN** 优先采用核心提供的非空值，并显示链式图标、可截断的目标名及完整提示，切换目标时清理旧映射
