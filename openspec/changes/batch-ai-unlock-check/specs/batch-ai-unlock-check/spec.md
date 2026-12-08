## ADDED Requirements

### Requirement: Isolated concurrent batch AI unlock probing
系统 SHALL 通过独立临时 mihomo 探测进程与多 Worker 本地回环 HTTP `listeners` 对目标策略组或代理提供商内的节点并发执行 Gemini + Google 送中、Google 送中、ChatGPT 或 Claude 地区检测，不得切换主核心策略组或修改原生配置文件。

#### Scenario: Probe detects Google CN redirection alongside Gemini availability
- **WHEN** 用户选择「Gemini + 送中」或「Google 送中」模式发起批量检测
- **THEN** 探测引擎通过每个 Worker 的显式代理请求 `https://www.youtube.com/premium`（携带 GDPR 同意 Cookie），若响应跳转到 `google.cn`、页面包含 `www.google.cn` 或 `INNERTUBE_CONTEXT_GL` / `contentRegion` 为 `CN` 则判定为已送中（`CN`），否则提取 2 字母 Google 归属地区码判定为未送中；在「Gemini + 送中」模式下同时并发执行 `gemini.google.com/app` 可用性检测并在结果行并排展示两项结果

#### Scenario: Probe config isolates listeners and preserves local provider caches
- **WHEN** 用户对本地配置中的策略组发起批量解锁检测
- **THEN** 探测引擎在独立临时目录生成配置，剥离主核心代理端口与 `tun`，复制已有本地 provider 缓存并禁用后台健康检查，为并发 Worker 分配 `127.0.0.1:0` 的 HTTP `listeners` 与内部 `select` 组，不影响用户正在运行的主核心与现有连接

#### Scenario: Concurrent workers stream per-node unlock results and clean up on finish or cancel
- **WHEN** 批量检测正在运行或被用户主动停止、关闭弹窗
- **THEN** 每个节点在开始检测与完成后实时更新状态、地区码与耗时；检测结束或取消时立即终止进行中的网络探测与临时 mihomo 子进程，并清理临时目录

#### Scenario: Filter built-in targets and optionally skip known timed-out nodes
- **WHEN** 构造待测节点清单且用户开启「跳过已知超时节点」
- **THEN** 自动跳过 `DIRECT`、`REJECT`、`REJECT-DROP`、`PASS`、`COMPATIBLE` 等内置非节点目标以及当前策略组内已记录超时的节点，并保留剩余节点的原始去重顺序

### Requirement: Proxy group and provider menu entries and interactive batch unlock sheet
代理页策略组右键菜单与代理提供商操作菜单（`…` 菜单与右键菜单）SHALL 提供批量检测解锁入口，弹窗 SHALL 支持按代理提供商或策略组切换测试范围、切换检测目标（Gemini / ChatGPT / Claude）、流式筛选排序、复制已解锁节点列表，以及在手动策略组内一键切换至已解锁节点。

#### Scenario: Launch batch unlock check from proxy group context menu
- **WHEN** 用户在代理页右键点击某个策略组（如 `jp-手动`）并选择「批量检测解锁…」
- **THEN** 打开批量解锁检测弹窗并自动预选该策略组，默认检测目标为 Gemini，且允许切换为 ChatGPT 或 Claude 以及其他策略组或代理提供商

#### Scenario: Launch batch unlock check from proxy provider actions menu
- **WHEN** 用户在代理页点击已加载节点的代理提供商（如 `cx`）的 `…` 操作菜单或右键菜单并选择「批量检测解锁…」
- **THEN** 打开批量解锁检测弹窗并自动预选该代理提供商，列出该提供商下的全部可测节点，使用限定到该提供商（`use: [<provider>]`）的临时隔离探测配置并发检测解锁情况，且不展示仅适用于策略组的单组切换按钮

#### Scenario: Switch directly to an unlocked node in a selectable group
- **WHEN** 批量检测返回某个已解锁节点且目标策略组支持手动选节点（如 `select`）
- **THEN** 用户点击该行右侧「选用」按钮后直接调用主核心切换该策略组至目标节点，并在界面同步高亮当前已选状态

#### Scenario: Remote target clearly reports local-only constraint
- **WHEN** 当前连接目标为远程托管机器
- **THEN** 批测弹窗显示清晰的本地核心限定说明并禁用启动按钮，不尝试在远程主核心上串行切换节点

#### Scenario: Batch unlock sheet integrates with modal dismissal guards
- **WHEN** 批量解锁检测弹窗处于打开状态
- **THEN** `AppViewModel.hasPresentedSheetContext` 返回 `true`，外部点击不会意外关闭主面板，且关闭弹窗时自动停止进行中的探测任务
