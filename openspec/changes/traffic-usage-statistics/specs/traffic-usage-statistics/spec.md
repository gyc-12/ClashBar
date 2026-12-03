## ADDED Requirements

### Requirement: Persistent differential traffic statistics in local SQLite
系统 SHALL 通过后台订阅 mihomo `/connections` WebSocket 原始载荷对全部活跃连接执行增量差分记账，并将按应用、域名与出站类型（代理/直连）聚合的分桶数据持久化到本地 SQLite 数据库，不得修改用户原生配置文件。

#### Scenario: Differential accounting avoids double counting and handles resets safely
- **WHEN** 连续收到包含相同连接 `id` 且上传/下载累计字节递增的 `/connections` 快照，以及核心重启后字节数回落或连接关闭消失
- **THEN** 采集器仅累加相邻快照的正向增量（不重复计数），连接回落时重置基线不产生负值，消失的连接移出活跃表

#### Scenario: Full payload decoding is not truncated by the UI 120-connection limit
- **WHEN** 当前活跃连接数超过 120 条
- **THEN** 统计采集器解码并计入全部活跃连接的流量增量，而 UI 连接列表仍维持既有展示上限与性能约束

#### Scenario: Outbound classification separates proxy and direct traffic
- **WHEN** 连接的 mihomo `chains` 末跳（`chains.first`）为 `DIRECT` 或 `PASS` 与其他代理节点
- **THEN** 前者归类为直连流量，后者归类为代理流量；按 `all` / `proxy` / `direct` 查询时返回准确汇总与排行

#### Scenario: Dual-granularity rollup and retention keep SQLite bounded
- **WHEN** 数据库中存在超过 7 天的小时分桶或超过 90 天的历史分桶
- **THEN** 系统自动将超过 7 天的小时分桶原子归并入天分桶，并清理超过 90 天的过期记录，保证数据库体积长期受控

### Requirement: Day, week, and month traffic rankings with drill-down UI
面板 SHALL 在代理页速率栏与连接页控制栏提供流量统计入口，弹窗 SHALL 支持按天/周/月与代理/直连口径查看趋势图、应用排行、域名排行及行内下钻明细，并纳入模态弹窗关闭守卫。

#### Scenario: Inspect top apps and domains across 1 day, 7 days, and 30 days
- **WHEN** 用户打开流量统计弹窗并切换时间范围（今天 / 近 7 天 / 近 30 天）、口径（全部 / 仅代理 / 仅直连）或维度（按应用 / 按域名）
- **THEN** 先将待刷盘增量写入 SQLite 再查询，展示对应时间段的趋势柱状图、上传/下载总计、代理/直连占比，以及按总流量从高到低排序的排行榜

#### Scenario: Drill down between apps and domains
- **WHEN** 用户点击应用排行中的某一项或域名排行中的某一项
- **THEN** 展开该应用消耗流量最多的 Top 域名列表（或该域名对应的 Top 应用列表）

#### Scenario: Background collection toggle and safe data clearing
- **WHEN** 用户在系统设置中关闭「后台流量统计」，或在统计弹窗中确认「清空统计」
- **THEN** 关闭开关后隐藏面板不再维持后台 `/connections` 流；确认清空后仅移除当前目标机器的历史统计记录并刷新视图

#### Scenario: Traffic statistics sheet integrates with modal dismissal guards
- **WHEN** 流量统计弹窗处于打开状态
- **THEN** `AppViewModel.hasPresentedSheetContext` 返回 `true`，外部点击不会意外关闭主面板
