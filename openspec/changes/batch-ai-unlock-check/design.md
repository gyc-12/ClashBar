## Context

ClashBar 已经具备两项关键基础能力：
1. `GeminiRegionProbe` 与 `NetworkDiagnosticsProbe`：通过代理抓取真实网页正文，精准区分 Gemini（`45631641: true` 与三字母地区码）、ChatGPT（`cdn-cgi/trace` + 页面内容）与 Claude 的可用地区、地区受限与风控/待定状态。
2. `ProxyProviderProbe`：在 `0o700` 临时目录中复制本地配置与 provider 缓存，以独立子进程运行 mihomo 并在 `defer` 中可靠回收进程与临时文件。

批量测试策略组内所有节点的核心约束在于：**既不能切换主核心中的策略组（防止中断正常连接与受制于当前分流规则），又不能串行逐一探测导致 30+ 节点耗时过长**。

## Goals / Non-Goals

**Goals**
- 在完全不触碰、不切换主核心与不修改原生 YAML 配置文件的前提下，对任意策略组内的节点并发检测 Gemini / ChatGPT / Claude 解锁状态。
- 支持流式进度回报、随时取消并立即回收所有临时 `mihomo` 与 `curl` 子进程。
- 在策略组右键菜单直接触发，结果按解锁状态与耗时实时排序，并支持手动策略组一键切换至指定节点与复制已解锁节点列表。

**Non-Goals**
- 不在第一版对远程托管机器执行批量解锁检测（远程机器缺少本地核心与原生配置环境，面板清晰提示仅本地核心可用）。
- 不将检测结果持久化写入用户 YAML 或引入额外数据库。
- 不在本变更中自动改写或生成新的原生策略组。

## Decisions

### 1. 原生文件、运行态与订阅覆盖更新的关系
- **原生文件**：批测仅以只读方式读取当前选中的本地配置文件，绝不回写原生 YAML，也不修改任何本地 provider 缓存文件；即使后续远程订阅覆盖更新配置文件，也不会丢失或破坏任何私有状态。
- **运行态隔离**：批测在独立临时目录中生成精简配置，保留原配置的 `proxies`、`proxy-providers`（复制到临时目录并关闭定时更新与健康检查）、`proxy-groups`（同步运行态已选节点以便嵌套子组一致，并将组内自动测速指向本地无效地址）、`hosts`、`ipv6` 与 `tls`，同时显式剥离 `tun`、`mixed-port`、`port`、`socks-port`、`redir-port`、`tproxy-port`、`listeners` 与 `external-ui`，彻底避免与主核心端口或接口冲突。
- **运行态一键切换**：用户点击批测结果中的「选用」按钮时，调用现有主核心 API `switchProxy(group:target:)`，与代理页手选节点行为完全一致，不影响原生配置文件。

### 2. 多 Worker Listener 并发路由机制
- 在临时配置中为每个并发 Worker（默认 `min(5, nodes.count)`）生成一个内部 `select` 策略组 `__clashbar_unlock_<i>`：
  - 当测试来源为策略组时，配置 `include-all: true` 并显式列出既有策略组名与 `DIRECT`，以同时覆盖内联节点、订阅提供者节点与嵌套子组；
  - 当测试来源为指定代理提供商（`providerName`）且该提供商存在于配置 `proxy-providers` 中时，配置 `use: [<providerName>]` 与 `proxies: [DIRECT]`，且仅等待目标提供商加载就绪，避免跨提供商同名节点冲突或无关提供商拖慢启动；
  - 同时为每个 Worker 绑定一个 `127.0.0.1`、`port: 0` 的 HTTP `listener`（`name: cb-unlock-<i>`，`proxy: __clashbar_unlock_<i>`）。
- 临时 mihomo 启动后，从 `probe.log` 解析 `RESTful API listening at: 127.0.0.1:<port>` 与每个 `HTTP[cb-unlock-<i>] proxy listening at: 127.0.0.1:<port>`。
- Swift 并发 `TaskGroup` 分配 Worker 从原子游标依次领取待测节点：调用临时核心 `PUT /proxies/__clashbar_unlock_<i>` 切到该节点 → 使用对应 `http://127.0.0.1:<listenerPort>` 代理调用 `GeminiRegionProbe` / `NetworkDiagnosticsProbe` → 统计耗时并流式回调 UI。
- 任务结束、视图关闭或用户点击停止时，取消任务立即中止进行中的 `curl` 子进程，并在 `defer` 中 `SIGKILL` 临时 mihomo 进程且删除临时目录。

### 3. 候选节点过滤与呈现排序
- 自动排除 mihomo 内置特殊目标（`DIRECT`、`REJECT`、`REJECT-DROP`、`PASS`、`COMPATIBLE`），去重并保留原顺序。
- 提供「跳过已知超时节点」开关，复用主核心已记录的 `timedOutNodes` 提前跳过死节点以缩短耗时。
- 结果列表按状态分层排序：**已解锁（按耗时升序）→ 检测中 → 无法判断 → 地区受限 → 超时/不可达 → 待检测（保持原序）**，并支持按状态筛选与关键词搜索。

## Risks / Trade-offs

- **Google / Cloudflare 并发风控**：并发过高易触发 `unusual traffic` 或 CF 质询。默认限制 5 并发，并在结果中明确区分「地区受限」与「需验证/无法判断」。
- **临时进程启动耗时与内存**：单次批测拉起一个无 TUN 轻量 mihomo 进程约需 0.2~1 秒；批测结束后立刻回收，不常驻后台。
- **远程机器场景**：远程托管模式无法在本地拉起匹配远程拓扑的临时核心，弹窗内明确提示「批量节点解锁检测仅支持本地核心」，不走会干扰主核心的串行切换兜底。
