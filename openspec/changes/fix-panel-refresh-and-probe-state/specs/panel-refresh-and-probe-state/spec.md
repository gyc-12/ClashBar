## ADDED Requirements

### Requirement: 批量检测回调与翻译
面板 SHALL 仅接受当前检测轮次的回调，并提供中英双语的状态徽章。

#### Scenario: 立即重测
- **WHEN** 停止后立即重测，旧轮次返回进度、结束、取消或错误
- **THEN** 当前结果、进度、错误与任务句柄保持本轮状态

#### Scenario: 两种语言同时漏键
- **WHEN** 源码引用双语表均未定义的翻译字面量
- **THEN** 测试报告缺失键及来源

### Requirement: 终端代理命令
面板 SHALL 按目标主机和可用协议导出代理变量。

#### Scenario: 单协议与混合端口
- **WHEN** 本机或远程机器开启 HTTP、SOCKS 或混合端口
- **THEN** HTTP 输出 http_proxy 和 https_proxy，SOCKS 输出 all_proxy，混合端口输出全部，IPv6 地址带方括号

### Requirement: 采集生命周期
面板 SHALL 按核心、目标及可见性安排刷新，取消和过期结果 MUST 保留当前 API 健康状态。

#### Scenario: 开面板与恢复网络
- **WHEN** 打开面板或短暂离线后仍有运行中的核心
- **THEN** 本地停核时无周期请求，运行时由页面激活首次刷新，周期任务延后执行，网络恢复后重建缺失的采集任务

#### Scenario: 持续集成
- **WHEN** 提交拉取请求或推送到 main
- **THEN** 执行 Swift 构建、测试及严格 OpenSpec 校验
