## 1. 规格与基础探针扩展
- [x] 1.1 创建 `batch-ai-unlock-check` OpenSpec 提案、设计、规格与任务文档
- [x] 1.2 为 `GeminiRegionProbe` 与 `NetworkDiagnosticsProbe` 补充接收显式代理 `URL` 的重载，复用 Gemini / ChatGPT / Claude 解析逻辑

## 2. 独立临时 mihomo 批测引擎
- [x] 2.1 新增 `BatchAIUnlockProbe.swift`，实现候选节点过滤（跳过内置目标与可选跳过超时节点）、状态排序模型及隔离临时配置生成（剥离 `tun`/主端口、复制 provider 缓存、生成多 Worker `listeners` 与 `include-all` 内部组）
- [x] 2.2 实现临时 mihomo 启动日志解析（controller 端口与各 Worker HTTP listener 端口）、并发 Worker 池流式检测及取消/异常时的可靠进程与临时目录清理

## 3. 策略组右键入口与批测弹窗 UI
- [x] 3.1 在 `AppViewModel`、`AppViewModel+Polling`、`MenuBarRootView` 接入 `batchUnlockGroupName` 状态与 `hasPresentedSheetContext` 守卫
- [x] 3.2 在 `ProxyProvidersAndGroupsView` 的策略组右键菜单新增「批量检测解锁…」入口
- [x] 3.3 新增 `BatchAIUnlockView.swift`，提供策略组与 AI 目标切换、跳过超时开关、实时进度条、状态筛选胶囊、搜索、排序结果列表、一键切换节点与复制已解锁节点列表
- [x] 3.4 同步维护 `zh-Hans` 与 `en` 本地化文案

## 4. 测试、CodeGraph 与打包验证
- [x] 4.1 新增单元与独立临时目录真实内核集成测试（`BatchAIUnlockTests.swift`）并补充呈现/守卫单测
- [x] 4.2 运行 `make graph` 更新 CodeGraph 并检查调用影响，运行 `swift build`、`swift test`、`make spec-check` 与 `git diff --check`
- [x] 4.3 构建并校验新的本地 Apple Silicon DMG 安装包
