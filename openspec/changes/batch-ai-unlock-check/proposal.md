## Why

用户在排查某个手动策略组（例如 `jp-手动`）中的大量节点时，需要快速筛选出哪些节点真正解锁并可正常访问 Gemini、ChatGPT 或 Claude。mihomo 自带的 `/delay` 接口只能判断 HTTP 状态码与延迟，无法识别地区限制页或人机验证页；而在主核心上串行切换节点既慢又会中断现有流量，且在分流规则未指向目标策略组时会测出错误结果。因此需要基于独立临时 mihomo 探测进程实现零干扰、高并发的策略组批量 AI 解锁检测，并支持检测结果一键切换节点。

## What Changes

- **独立临时 mihomo 多 Worker 并发探测引擎**：新增 `BatchAIUnlockProbe`，复用当前本地配置与本地 provider 缓存，在隔离临时目录拉起轻量 mihomo 进程（移除 `tun` 与主代理端口、仅开启 `127.0.0.1:0` 回环 `listeners` 与内部 `select` Worker 组），以 4~6 并发对目标策略组或代理提供商内节点依次执行 **Gemini + Google 送中**、**Google 送中**、**ChatGPT** 或 **Claude** 页面检测，流式回报每个节点的 Google 归属地（是否送中 `CN`）、地区码、状态与耗时，结束或取消时立即销毁临时进程与目录。
- **单代理探针重载与 Google 送中检测**：为 `GeminiRegionProbe` 与 `NetworkDiagnosticsProbe` 补充接收显式代理 `URL` 的入口，并参考开源 `RegionRestrictionCheck` / `IPQuality` 实现基于 `https://www.youtube.com/premium`（`www.google.cn`、`INNERTUBE_CONTEXT_GL`、`contentRegion`）的 Google 送中（Geo-IP 归属 `CN`）检测。
- **策略组与代理提供商入口及批测弹窗**：在代理页策略组右键菜单以及代理提供商操作菜单（`…` 菜单与右键菜单）均提供「批量检测解锁…」入口，打开原生 `ModalSheetContainer` 弹窗，默认提供「Gemini + 送中」并行双检模式（同时展示是否被 Google 送中与 Gemini 可用性），支持在代理提供商与策略组之间切换以及切换检测目标（Gemini + 送中 / Google 送中 / ChatGPT / Claude）、跳过已知超时节点、实时进度与状态筛选（含「已送中」专项筛选）、按解锁状态和耗时排序、复制已解锁节点名，以及在手动策略组内一键切换至任意已解锁节点。
- **双语文案、面板状态守卫与测试**：补充 `zh-Hans` / `en` 本地化键，将批测弹窗纳入 `hasPresentedSheetContext` 外部点击与 `Esc` 守卫，补充单元测试与独立临时目录真实内核集成测试。

## Capabilities

### New Capabilities
- `batch-ai-unlock-check`: 基于独立临时 mihomo 多 Listener Worker 池的策略组批量 AI（Gemini / ChatGPT / Claude）解锁检测、流式结果展示与一键切换节点能力。

## Impact

涉及代理页策略组右键菜单、根面板 Sheet 管理、`AppViewModel` 状态守卫、AI 地区检测服务、新建独立批测引擎与弹窗视图、中英文文案及单元/集成测试；不修改用户原生配置文件，不新增私有数据库，不影响用户正在运行的主核心与现有连接。
