## Why

ClashBar 当前仅展示本次运行期间的实时速率与瞬时活跃连接，关闭面板或重启核心后历史流量明细即丢失，用户无法回顾一天、一周或一个月内究竟是哪个应用或域名消耗了最多流量，也难以区分哪些消耗占用了代理配额、哪些属于直连流量。因此需要基于 mihomo 原生 `/connections` WebSocket 增量差分与本地 SQLite 持久化聚合，补齐长期流量统计与排行分析能力。

## What Changes

- **原生 SQLite 流量统计存储（零外部依赖）**：新增 `TrafficStatisticsStore`，使用 macOS 系统自带 `SQLite3`（WAL 模式）在 `~/Library/Application Support/clashbar/traffic-stats.sqlite` 持久化按小时（近 7 天）与按天（近 90 天）滚存聚合的流量分桶数据，完整记录目标实例、应用名/路径、域名/目标地址、出站类型（代理/直连）、上传/下载字节与连接命中数，绝不修改或污染用户原生 YAML 配置。
- **后台零干扰差分采集器**：新增 `TrafficStatisticsCollector` Actor，直接从 `/connections` 原始 WebSocket 载荷解码全部活跃连接（不受 UI 列表 120 条截断限制），按连接 `id` 计算上传/下载字节增量并缓冲批量刷盘（每 30 秒、切目标、停核、退出或查询前自动刷盘）。面板关闭时以 2.5 秒轻量间隔仅在后台采集、不触发 SwiftUI 视图刷新；设置页提供「后台流量统计」开关。
- **流量统计分析弹窗与入口**：在代理页顶部速率条与连接页控制栏新增「流量统计」入口，打开原生 `ModalSheetContainer` 弹窗 `TrafficStatisticsView`，支持切换 `今天 / 近 7 天 / 近 30 天` 与 `全部 / 仅代理 / 仅直连` 口径，展示趋势柱状图、总上传/下载与代理/直连占比、按应用和按域名从高到低的流量排行、行内点击下钻（应用 → Top 域名 / 域名 → Top 应用）、搜索与清空确认。
- **双语文案、面板守卫与测试**：补充 `zh-Hans` / `en` 本地化键，将统计弹窗纳入 `hasPresentedSheetContext` 守卫，新增差分记账、SQLite 持久化/小时到天滚存/90 天清理、代理与直连分类及视图呈现测试。

## Capabilities

### New Capabilities
- `traffic-usage-statistics`: 基于 mihomo `/connections` 增量差分与本地 SQLite 分桶聚合的日/周/月应用与域名流量统计、代理/直连口径区分与排行下钻能力。

## Impact

涉及流采集策略（`AppViewModel+Polling` / `AppViewModel+Streams` / `AppViewModel+Lifecycle`）、设置页开关、代理页与连接页入口按钮、根面板 Sheet 守卫、新建 SQLite 统计存储/采集器与统计弹窗视图、中英文文案及测试；数据保存在 App Support 独立 SQLite 文件中，不修改用户原生配置文件，不影响配置脱离 App 运行。
