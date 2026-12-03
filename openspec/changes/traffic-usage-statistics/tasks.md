## 1. OpenSpec 与核心数据层
- [x] 1.1 创建 `traffic-usage-statistics` OpenSpec 提案、设计、规格与任务文档
- [x] 1.2 新增 `TrafficStatisticsModels.swift` 与 `TrafficStatisticsStore.swift`（原生 `SQLite3` WAL 模式、单表多维分桶、原子 upsert、7 天小时桶滚存至天桶与 90 天清理、趋势/排行/下钻查询与清空）
- [x] 1.3 新增串行隔离的 `TrafficStatisticsCollector.swift`（全量解码 `/connections` 原始载荷、按连接 ID 差分记账、代理/直连与域名/应用归一化、30 秒/阈值自动刷盘与退出同步刷盘）

## 2. 流采集策略、设置开关与弹窗接入
- [x] 2.1 在 `AppViewModel`、`AppViewModel+Polling`、`AppViewModel+Streams`、`AppViewModel+Lifecycle` 接入 `trafficStatisticsEnabled`、`showsTrafficStatistics`、`hasPresentedSheetContext` 守卫、后台 2.5s 静默采集策略及停核/退出刷盘
- [x] 2.2 在 `SystemTabView` 基础设置卡片新增「后台流量统计」开关
- [x] 2.3 在 `ProxyTabView`（速率条右侧）与 `ConnectionsTabView`（控制卡工具栏）新增「流量统计」入口按钮，在 `MenuBarRootView` 挂载 `TrafficStatisticsView` 弹窗
- [x] 2.4 新增 `TrafficStatisticsView.swift`，实现今天/近7天/近30天切换、全部/仅代理/仅直连筛选、原生趋势柱状图、代理/直连占比汇总、按应用/按域名从高到低排行、点击行内下钻、搜索、`find-process-mode: off` 温和提示与清空确认
- [x] 2.5 同步维护 `zh-Hans` 与 `en` 本地化文案

## 3. 测试、CodeGraph 与本地验证打包
- [x] 3.1 新增 `TrafficStatisticsTests.swift`，覆盖差分记账（增量/防重复/回落重置/超过 120 条不截断）、代理与直连分类、SQLite 读写与滚存清理、日/周/月与下钻查询、Sheet 守卫与后台采集策略单测
- [x] 3.2 运行 `make graph` 更新 CodeGraph 并核对符号影响，运行 `swift build`、`swift test`、`make spec-check` 与 `git diff --check`
- [x] 3.3 构建并校验本地 Apple Silicon DMG 安装包（`BUILD_NUMBER=243`），并导出/检查统计弹窗视觉渲染图
