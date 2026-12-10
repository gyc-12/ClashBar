## ADDED Requirements

### Requirement: Application and file icons use bounded bitmaps

面板品牌图标 SHALL 缓存单层 96 × 96 px、48 × 48 pt 位图。传给 AppKit 的应用图标 MUST 使用单层 256 × 256 px、128 × 128 pt 位图。文件和应用图标 SHALL 共用至多 64 项的缩略图缓存，默认使用单层 48 × 48 px、24 × 24 pt 位图。

#### Scenario: Change the application icon

- **WHEN** 用户切换图标样式
- **THEN** 应用图标和面板使用对应样式的降采样位图
- **AND** 可写应用包按既有行为同步 Finder 图标，恢复默认时使用内置 `.icns`

#### Scenario: View the same application in different panels

- **WHEN** 应用规则和流量统计请求同一路径与像素尺寸的图标
- **THEN** 两处复用缓存的单层位图

### Requirement: Proxy group icons preserve downloaded data

策略组图标内存缓存 SHALL 将原始字节成本限制为 4 MiB。展示时 SHALL 优先使用长边最多 64 px 的 ImageIO 缩略图。栅格下载与磁盘缓存 MUST 保留原字节，并沿用既有内容校验和 SVG 外部引用限制。

#### Scenario: Reopen a panel with a cached PNG

- **WHEN** 内存数据已经清理且磁盘缓存仍有效
- **THEN** 从磁盘读取原始 PNG，无需再次下载
- **AND** 生成用于展示的轻量图像

### Requirement: Status bar uses its screen scale

状态栏 SHALL 每次只绘制当前有效缩放系数对应的位图。缩放系数 MUST 限制在 1 至 3，依次取状态栏屏幕、主屏或默认值 2。

#### Scenario: Move to a screen with a different scale

- **WHEN** 状态栏所在窗口的缩放系数变化
- **THEN** 即使网速和运行状态相同，也生成一份适配新缩放系数的位图

### Requirement: Closing transient UI releases its caches

面板关闭和状态栏控制器退出时 SHALL 清理文件图标、连接文本测量、规则展示、原生测速配置与策略组图标内存缓存。横幅隐藏后 SHALL 卸载内容控制器。连接文本测量缓存 SHALL 限制为 512 项。

#### Scenario: Close and reopen the panel

- **WHEN** 用户关闭后再次打开面板
- **THEN** 需要的展示数据按当前输入重新生成，磁盘和 mihomo 原生配置仍可读取

### Requirement: Traffic statistics releases idle SQLite pages

流量统计连接 MUST 将 `PRAGMA cache_size` 设为 `-512`，并在维护和报表查询结束后释放闲置页。查询、写入、归并和留存语义 SHALL 保持既有行为。

#### Scenario: Finish a report query

- **WHEN** 报表读取事务结束
- **THEN** 报表基于同一快照，SQLite 连接归还闲置页内存

### Requirement: Global commands only publish changes used by menus

全局快捷命令 SHALL 观察去重的菜单状态。后台流量、连接、日志及其他与菜单呈现无关的状态变化 MUST 保持菜单状态不变。

#### Scenario: Change a command state

- **WHEN** 语言、TUN 菜单标题、模式可用性或核心操作的可用性和标题发生变化
- **THEN** 快捷命令刷新对应呈现，执行时使用当前目标和运行态
