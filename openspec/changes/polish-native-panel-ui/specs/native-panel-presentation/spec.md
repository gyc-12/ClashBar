## ADDED Requirements

### Requirement: Consistent native typography and surfaces
The app SHALL 使用系统界面字体、专用技术等宽字体和统一内嵌卡片，在中文、英文及浅深色外观下保持清晰层级。

#### Scenario: Read interface labels and technical data
- **WHEN** 用户查看导航、组名称、端口、日志或规则表达式
- **THEN** 界面文字使用系统字体，技术内容使用等宽字体，数值保持对齐

#### Scenario: Hover or focus an icon action
- **WHEN** 用户将鼠标悬停或键盘聚焦到编辑笔、详情、测速、刷新、标题栏 WebUI / 浏览器快捷分流或更多菜单等紧凑图标按钮上
- **THEN** 按钮提供完整方形点击热区与圆角变色悬停背景，图标同步高亮；禁用状态不显示误导性悬停高亮

#### Scenario: Open a nested icon menu
- **WHEN** 用户在代理页打开策略组更多菜单并移向「编辑策略组」子菜单
- **THEN** 原生菜单在流量、连接和内存轮询刷新期间保持打开，子菜单可以聚焦和选择，关闭后图标按钮不残留错误悬停高亮

#### Scenario: Add a routing rule from a live row
- **WHEN** 用户右键或按住 Control 点按连接、mihomo 日志或规则行，移入「添加分流规则」子菜单时列表仍在刷新
- **THEN** 子菜单保持可聚焦，选择操作针对打开菜单时的目标；本地不可编辑时选项禁用，远程目标只显示本地限制提示，无可解析目标时不显示子菜单
- **AND** 行的普通点击、关闭或编辑按钮、悬停、提示和滚动仍按原方式工作，不弹出空菜单

#### Scenario: Unified native context menus across panel controls
- **WHEN** 用户右键或按住 Control 点按策略组行、配置切换弹窗中的配置项或规则页刷新按钮
- **THEN** 均弹出原生 `NSMenu`，不受实时刷新影响；在附属弹窗内跟踪右键菜单时不会误关闭宿主弹窗，且保留绑定 Wi-Fi、复制订阅链接、删除配置和更新规则集等原有动作

#### Scenario: Reduce transparency
- **WHEN** 系统启用减少透明度
- **THEN** 卡片使用可读的实色背景，文字和选中状态仍清晰

### Requirement: Panel navigation and bounded layout
The app SHALL 使用 376pt 面板、紧凑水平模式切换和清晰页面选中状态，并把头部、导航和底部操作纳入屏幕高度限制。

#### Scenario: Switch to a long list
- **WHEN** 用户进入规则、连接或日志页并滚动
- **THEN** 内容在可用区域滚动，过滤工具保持置顶，导航和页脚仍可访问

#### Scenario: Short available screen
- **WHEN** 屏幕可用高度小于内容高度
- **THEN** 面板不超出最大高度，内容仍可滚动且底部操作可见；规则统计和来源可以滚出，置顶筛选区下仍能完整阅读规则行

#### Scenario: English page labels
- **WHEN** 用户使用英文界面
- **THEN** 页面导航按文字所需宽度布局，Connections 等标签完整显示，辅助功能名称保持一致

#### Scenario: Open the configuration switcher
- **WHEN** 用户打开「切换配置」
- **THEN** 配置列表、管理操作和 Wi-Fi 自动切换使用与主面板一致的卡片，当前文件有勾选标记；远程刷新、右键绑定和删除保持可用，长列表可滚动

#### Scenario: Guard modal sheets from outside clicks
- **WHEN** 面板处于未固定状态且已打开任意 Sheet 弹窗（含原位规则编辑、应用分流编辑、连接详情、策略组详情或远程机器管理）
- **THEN** 点击面板外部不会关闭主面板或正在编辑的弹窗

#### Scenario: Status bar quick menu and panel shortcuts
- **WHEN** 用户右键点击状态栏图标，或在面板打开且无 Sheet 遮挡时按下 `Esc`、`⌘1` 至 `⌘5` 或 `⌘F`
- **THEN** 右键状态栏图标弹出原生快捷菜单，可打开面板、切换代理模式、开关系统代理/TUN、启停核心或退出；面板内 `⌘1` 至 `⌘5` 切换页面，`⌘F` 聚焦当前列表页搜索框，`Esc` 优先关闭侧边弹窗并在未编辑且未固定时关闭主面板

### Requirement: Readable traffic dashboard
The app SHALL 在节点页默认以单行紧凑条呈现实时上下行速率、连接数与内存，并通过系统设置中的开关控制是否显示平滑流量曲线图。

#### Scenario: Traffic chart toggled off by default
- **WHEN** 用户首次打开节点页或未开启流量曲线图开关
- **THEN** 顶部只显示紧凑的单行速率与状态摘要，不渲染曲线图，为下方提供商和策略组保留首屏空间
- **AND** 点击状态摘要中的活跃连接数可直接切换到连接页

#### Scenario: Traffic peaks
- **WHEN** 用户开启流量曲线图开关且历史包含尖峰、零值或持续相等值
- **THEN** 曲线不遮挡文字、不产生负流量或越界峰值，空历史和单点可以正常显示

### Requirement: Accessible proxy controls and latency disclosure
The app SHALL 在节点页以双列磁贴呈现系统代理与 TUN，在系统设置页提供切换配置与终端代理命令入口，保留原有操作边界，并按语义区分延迟与逐步显示次要操作。

#### Scenario: Compact system proxy and TUN cards
- **WHEN** 用户查看节点页的系统代理与 TUN 双列开关卡片
- **THEN** 两张卡片使用单排横向布局并保持 44 至 46pt 等高高度，标题单行完整显示，不再常驻「已开启 / 已关闭」文案；系统代理副行仅在应用中或远程作用域时出现，TUN 副行显示应用状态或可独立点击的协议栈菜单

#### Scenario: Toggle card state styling
- **WHEN** 系统代理或 TUN 处于开启、关闭或正在应用状态
- **THEN** 开启态显示克制的主题色轻底染与细描边，关闭态保持中性卡片表面，减少透明度时使用可读实色背景；VoiceOver 仍播报准确的开关状态

#### Scenario: Hover or focus a group
- **WHEN** 用户悬停或通过键盘聚焦策略组操作
- **THEN** 显示测量时间和测速入口，辅助功能仍可访问测速，行布局不跳动

#### Scenario: Distinguish latency states
- **WHEN** 节点未测量、失败或返回不同延迟
- **THEN** 文字与颜色共同区分状态，绿为小于 150ms，琥珀为 150 至 350ms，珊瑚为超过 350ms

#### Scenario: Open a node menu
- **WHEN** 用户打开指定宽度的节点菜单
- **THEN** 内边距计入外部面板尺寸，选中状态、节点名和延迟胶囊位于可见区域内，超长内容可滚动

#### Scenario: Read a nested group's current selection
- **WHEN** 二级节点菜单中的策略组有可解析的当前选择
- **THEN** 320pt 菜单内使用 46pt 双行：类型标签紧跟组名，与组名左对齐的副行显示 `↳` 和当前节点，多层选择以 ` › ` 相连；长文本中间截断，悬停可读含起始组的完整链路、类型与延迟
- **AND** VoiceOver 可读组名、当前选择和延迟，选中态与独立测速操作仍可访问

#### Scenario: Keep unresolved rows compact
- **WHEN** 菜单项是普通节点、DIRECT / REJECT、空组或没有当前选择的组
- **THEN** 保留 40pt 单行与右侧类型标签，不显示空副行或推测出的节点

#### Scenario: Search and locate nodes in a large group popover
- **WHEN** 策略组包含较多节点（超过 12 个）并打开二级节点菜单
- **THEN** 弹窗顶部固定展示带一键清空的节点搜索框，支持按名称或类型过滤并保持输入焦点不被鼠标移出误关；初次打开时自动滚动定位到当前选中节点

### Requirement: List filtering, live pause, and grouped rule expansion
The app SHALL 为列表搜索框提供一键清空与空态重置筛选，为连接与日志页提供暂停实时刷新的冻结快照，并在规则页按策略分组筛选时自动展开命中分组。

#### Scenario: Clear search text and reset empty filter states
- **WHEN** 用户在任意搜索框输入文字，或在规则、连接、日志页组合筛选后结果为空
- **THEN** 搜索框右侧显示一键清空按钮；筛选无匹配时展示提示并提供「重置筛选」按钮一键恢复全部筛选条件

#### Scenario: Pause live updates on connections and logs
- **WHEN** 用户在连接页或日志页点击暂停刷新
- **THEN** 冻结当前列表快照不再因实时流跳动，同时仍支持对冻结快照继续搜索、筛选或排序；控制卡内显示紧凑的已暂停提示条及一键恢复按钮，避免挤压工具栏；恢复后立即同步最新实时数据
- **AND** 连接数超过 120 条时数量徽章提示实际总连接数与 120 条展示上限；清空日志前弹出二次确认，筛选状态下复制日志优先复制当前筛选结果并显示复制反馈

#### Scenario: Auto-expand matched groups in grouped rules view
- **WHEN** 规则页处于「按策略分组」模式且存在搜索或筛选条件
- **THEN** 自动展开当前命中的策略分组并允许手动折叠；清空筛选后恢复用户原有的手动展开状态
- **AND** 规则搜索框独占一行完整展示占位符，筛选控件与列头位于同一吸顶卡片内且列头与数据列对齐

#### Scenario: Visual alignment across proxy providers, connections, and settings
- **WHEN** 用户在中文或英文界面查看代理提供者用量条、连接列表与设置页核心卡片
- **THEN** 代理提供者用量与进度条右侧与操作区右缘对齐；连接页协议与排序按钮使用紧凑标签避免英文截断，行内图标与文字留有清晰间距，关闭按钮仅在悬停/聚焦时浮层显示以保持左右对称；设置页卡片末行不残留多余底部分隔线

#### Scenario: Click-to-open settings popovers and unsaved exceptions feedback
- **WHEN** 用户鼠标划过设置页下拉选项或顶部机器切换控件，或修改系统代理绕过列表尚未保存
- **THEN** 设置页与顶部下拉菜单仅在点击时展开，避免划过误触；系统代理绕过列表存在未保存变更时显示未保存提示并高亮保存按钮

### Requirement: Native settings action lists
The app SHALL 将系统维护和配置管理操作呈现为与 macOS 原生菜单栏面板一致的整行列表，并保留原有禁用、更新反馈和弹窗关闭语义。

#### Scenario: Operate maintenance rows
- **WHEN** 用户查看系统设置页的维护卡片
- **THEN** 清理 FakeIP、清理 DNS、更新 Geo 数据库和打开内核目录分别显示为 IconBadge 加单行左对齐标题的整行按钮，行间使用从图标文字起点开始的缩进细分隔线，尾行不显示分隔线
- **AND** 每个可用行在悬停时显示整行高亮，点击整个行热区触发对应动作。前三条清理和更新操作随核心可维护状态禁用，打开内核目录始终可用

#### Scenario: Read Geo update state
- **WHEN** 用户查看或触发 Geo 数据库更新
- **THEN** 默认胶囊显示「检查更新 / Update」，更新中显示 mini ProgressView 与「更新中 / Updating」，完成后以绿色图标和「已更新 / Updated」反馈，失败后以红色图标和「更新失败 / Failed」反馈
- **AND** 更新期间沿用既有动作禁用规则，反馈自动清除后恢复默认检查更新状态

#### Scenario: Operate configuration management rows
- **WHEN** 用户打开「切换配置」并查看配置管理卡片
- **THEN** 标题栏的 Finder 入口使用 folder、访达 / Finder 与外部跳转图标组成的浅色胶囊，主体以四条约 30 至 32pt 的整行操作列出导入本地配置、导入订阅链接、刷新配置列表和更新订阅链接
- **AND** 每行具备独立悬停高亮、缩进细分隔线和与原动作一致的弹窗关闭后执行顺序。前两条以右箭头提示后续弹窗，后两条显示对应刷新图标，尾行不显示分隔线

### Requirement: Proxy port disclosure
The app SHALL 在设置页区分 HTTP / SOCKS5 共用的混合端口、独立 HTTP / SOCKS 端口与独立监听的透明代理端口，保留原生端口保存语义。

#### Scenario: Inspect the default mixed listener
- **WHEN** 仅混合端口设为 7890
- **THEN** 默认只展示带 HTTP、SOCKS5 共用标签的混合端口行，折叠栏说明两种协议共用 7890；展开后 HTTP / SOCKS 提示「共用 7890」，透明代理分隔说明下的 Redir / TProxy 均提示「未启用」

#### Scenario: Edit independent listeners
- **WHEN** 独立端口值在 1…65535 内或该输入框正在编辑
- **THEN** 折叠时仍显示该行；展开时次级行始终按 HTTP、SOCKS、Redir、TProxy 排列，所有次级端口启用时不显示折叠栏
- **AND** 折叠摘要只点名被收起且共用混合端口的协议；若没有此类协议，则显示收起的未启用数量

#### Scenario: Clear a listener
- **WHEN** 用户清空输入框或关闭混合端口
- **THEN** 空白输入回写为原生 `0`，不因清空而报端口非法；显示时 `0` 为空，混合关闭后不再提示共用；自动保存和回车提交沿用已有校验与写入入口

### Requirement: Consistent editors and diagnostics
The app SHALL 为编辑与诊断弹窗提供统一标题、滚动表单和固定操作栏，同时保留保存、失败恢复、备份与来源提示。

#### Scenario: Long form or save feedback
- **WHEN** 编辑器内容、错误或订阅提示超过可用区域
- **THEN** 内容可滚动，取消、保存或关闭操作仍可访问，保存中仍禁止意外关闭
- **AND** 远程机器管理采用统一 `ModalSheetContainer` 样式，支持删除前二次确认与编辑页测试连接；策略组详情使用正确的节点列表标题并支持整行点击切换；新建规则、提供商和策略组时自动聚焦首输入框；复制主机、连接 ID、订阅链接或日志后显示统一轻提示

### Requirement: Preserve native configuration behavior
The app SHALL 复用原有原生文件与运行态事务，界面优化不得引入私有持久化或隐式订阅合并。

#### Scenario: Save after UI optimization
- **WHEN** 用户通过更新后的界面保存规则或提供商
- **THEN** 结果仍直接写入 mihomo 原生配置，未应用状态和整份订阅覆盖提示准确保留
