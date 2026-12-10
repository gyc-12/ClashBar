## Context

`ruleItems` 存于 `ProxyStore`。原生文档、核心运行状态、目标机器和 UserDefaults 激活路径均可由测试或运行态直接修改。

## Decisions

- `ProxyStore.ruleItems` 的赋值及数组写回递增 revision。原生文档实际值变更递增 revision 并释放展示与测速缓存，相同文档刷新保留身份。
- 每次展示缓存读取只核对两个 revision、远程标记、运行标记和激活路径。缓存未命中时核验原生文件与运行规则的对应关系，展示数组按需创建。
- 悬停由独立行子视图持有。分流页单次 body 读取一次来源列表并传递计数及编辑列状态。
- 策略弹窗快照记录目标、配置路径与文档 revision。保存时从当前 ViewModel 读取文档，校验快照身份，再交给已有原生规则事务核对条目和磁盘原文。
- 测速配置按原生文档 revision 懒解析一次，继续按运行态、激活路径、重启待应用标记控制使用资格，并保留 API 字段优先级。
- 应用图标使用 MainActor 路径内存缓存。

## Native Configuration and Runtime

内存缓存服务于展示与诊断。持久数据继续使用 mihomo 原生 YAML。订阅覆盖或其他外部修改仍由原生事务比较文件快照并拒绝冲突写入。

## Validation

针对性单测覆盖类型分类与逐字段搜索、缓存命中数组复用、直接赋值失效、运行态和激活路径切换、测速配置复用与文档刷新。完成 swift build、swift test、OpenSpec、CodeGraph、差异空白检查及本地 DMG 打包。
