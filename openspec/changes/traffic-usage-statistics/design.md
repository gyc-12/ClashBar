## Context

主流原生 mihomo 生态客户端（Clash Verge Rev、Mihomo Party、Zashboard 等）大多仅提供实时活跃连接视图，重启核心即清零；社区成熟统计工具（如 `clash-traffic-audit`、`mihomo-connections-tracker`）普遍采用「订阅 `/connections` WebSocket → 按连接 ID 差分记账 → 本地 SQLite 分桶聚合」方案，在不魔改内核且无需苹果 NetworkExtension 系统扩展授权的前提下，准确捕捉应用与域名的大流量排行并区分代理与直连流量。

ClashBar 现有的 `ConnectionsSnapshot` 为了 UI 性能只保留前 120 条连接，且面板关闭时停用了 `/connections` 流。因此流量统计模块必须在后台直接消费 `/connections` 原始载荷，避免截断和主线程刷新开销。

## Goals / Non-Goals

**Goals**
- 支持查看 **今天（24 小时） / 近 7 天 / 近 30 天** 的流量趋势与 **按应用 / 按域名** 从高到低排行榜。
- 精确区分 **全部 / 仅代理 / 仅直连** 流量口径，支持应用与域名互相下钻查看明细。
- 使用系统原生 `SQLite3`（WAL 模式），零新增第三方依赖，自动滚存与过期清理控制磁盘占用。
- 后台采集不触发 SwiftUI 刷新，支持在设置页开关与随时清空统计数据。

**Non-Goals**
- 不引入 Apple NetworkExtension / System Extension，不统计未经过 mihomo 的系统旁路直连流量。
- 不修改用户原生 mihomo YAML 配置文件，不把统计数据库作为运行 mihomo 的前置依赖。
- 不存储逐条原始连接明细日志（仅按时间桶聚合，防止数据库无限增长）。

## Decisions

### 1. 原生文件、运行态与订阅覆盖更新的关系
- **原生文件**：统计数据独立存放在 `~/Library/Application Support/clashbar/traffic-stats.sqlite`，与用户 YAML 及订阅缓存完全解耦；远程订阅覆盖更新配置文件不会影响已有历史统计，用户脱离 ClashBar 直接运行 mihomo 也不受任何影响。
- **运行态采集**：采集器作为运行态 `/connections` WebSocket 的只读旁路消费者，不向 mihomo 写入任何配置或规则。检测到核心 `find-process-mode` 为 `off` 时，仅在 UI 提示应用维度的归因受限，不自动修改用户配置。

### 2. 连接差分与全量解码设计
- `AppViewModel.startConnectionsStream` 改为接收原始 WebSocket `Data` 载荷：
  - 若开启流量统计，直接将原始 `Data` 投递给后台 `TrafficStatisticsCollector` Actor；Actor 使用极简 `Decodable` 结构解码**全部**活跃连接（仅提取 `id`、`upload`、`download`、`chains`、`metadata.host`、`metadata.sniffHost`、`metadata.destinationIP`、`metadata.process`、`metadata.processPath`），不受 UI 120 条限制。
  - 仅在面板可见且处于 `.proxy` 或 `.connections` 标签页时，在主流程解码 `ConnectionsSnapshot` 更新 `connectionsStore`。
- 差分记账规则：
  - 维护 `activeConnections[id] = (upload, download)`；已存在连接计算 `max(0, cur - prev)`，若 `cur < prev`（如核心重启或 ID 复用）直接重置基线防止负数跳变；新连接以当前值入账并记 `conn_hits = 1`；从快照消失的连接移出活跃表。
  - 出站分类：取 mihomo `chains.first`（最终叶节点，见 `ConnectionDetailView` 约定）——`DIRECT` / `PASS` 归为 `direct`（0），`REJECT` / `REJECT-DROP` 不计入代理流量，其余归为 `proxy`（1）。
  - 域名归一化：依次取 `metadata.host` → `metadata.sniffHost` → `metadata.destinationIP`，去空白并转小写；应用归一化：优先 `metadata.process`，否则取 `metadata.processPath` 的文件名，缺失则存空串并由 UI 展示「未知进程」。

### 3. SQLite 单表多维分桶与双层滚存
- 表结构 `traffic_usage_buckets`（主键 `(target_id, granularity, bucket_ts, app_name, domain, outbound)`，`WITHOUT ROWID`）：
  - `granularity = 0`（小时桶，按本地时区整点对齐）保存近 7 天数据；
  - `granularity = 1`（天桶，按本地时区零点对齐）保存 7 天以上至 90 天数据；
  - 定期（打开库及每小时）在单个事务中把超过 7 天的小时桶聚合滚存至天桶并删除旧小时桶，同时清理超过 90 天的记录。
- 写入缓冲：内存中按 `(target_id, bucket_ts, app_name, domain, outbound)` 聚合，每 30 秒、缓冲达到 200 条、切换目标机器、停止核心、查询统计前以及 `shutdownForTermination()` 时刷盘；支持按 `target_id`（`local` 或远程机器 ID）隔离不同机器流量。

## Risks / Trade-offs

- **短连接采样边界**：2.5 秒后台采样间隔内建立并立刻关闭的极短小包连接可能漏计；对于产生主要流量的持续连接（下载、视频、同步、AI 流式响应），增量差分精度极高。
- **后台常驻 WebSocket 功耗**：面板关闭时将 `/connections` 间隔放宽至 `2500ms` 且完全跳过主线程 UI 解码/刷新，CPU 占用极低；同时在系统设置页提供「后台流量统计」开关供追求极致静默的用户关闭。
