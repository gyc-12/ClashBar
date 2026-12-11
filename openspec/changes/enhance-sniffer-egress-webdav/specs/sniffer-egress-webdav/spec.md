## ADDED Requirements

### Requirement: Native sniffer settings

本机面板 SHALL 读写原生 `sniffer` 的总开关、DNS 映射、纯 IP 嗅探、目标覆盖、HTTP/TLS/QUIC 协议和端口，以及跳过和强制嗅探域名。

#### Scenario: Edit or reject a draft

- **WHEN** 用户提交有效草稿
- **THEN** 保留其它原生字段，并对运行中的当前文件验证、热重载，失败时恢复文件和运行态
- **AND** 非法端口、文件冲突或远端目标均不覆盖本机草稿对应的文件

### Requirement: Portable WebDAV backups

面板 SHALL 支持 WebDAV 测试、建目录、列出、上传和下载版本化快照。密码 MUST 只持久化于钥匙串。

#### Scenario: Back up eligible configurations

- **WHEN** 用户备份本地配置
- **THEN** 上传版本、时间、主机和原生 YAML 配置，排除隐藏文件、链接、其它文件及凭据，记录成功时间

#### Scenario: Restore with confirmation and rollback

- **WHEN** 用户选择远端快照
- **THEN** 下载校验后显示时间和文件数，确认后先备份本机文件，再覆盖并按需重载
- **AND** 拒绝非法路径、重名、异常负载和不兼容版本，失败时回滚已写文件

### Requirement: Egress intelligence

诊断面板 SHALL 保留 IPv4/IPv6 基础结果，并通过同一代理为 IPv4 查询一次附加情报。

#### Scenario: Present evidence or degrade gracefully

- **WHEN** 服务返回可用的数据
- **THEN** 展示有依据的地址类型、国家比较和风险等级，可查看 ASN、组织、风险标记及分数
- **AND** 超时、限流或无法解析时保留基础结果，可对明确的云服务组织作保守判断
