## Result

2026-11-24，使用 Apple Swift 6.4 / arm64 完成五阶段 UI 实现和验证。已有代理提供商管理变更已单独推送到 `origin/main`，提交为 `0964441`。本次 UI 变更保留在本地工作区供查看，未提交或推送。

面板采用 376pt 宽度、12pt 边距和双列快捷磁贴；五个页面、编辑与诊断弹窗共用系统字体、卡片及技术等宽文本。原生 mihomo 文件、运行态操作和现有保存事务继续使用原有入口。

## Validation

| 检查 | 结果 |
| --- | --- |
| `swift build` | 通过，无编译失败 |
| `swift test` | 80 个测试定义，66 个执行通过，14 个可选测试按环境条件跳过；无失败 |
| `NativePanelPresentationTests` | 7 项通过，覆盖曲线边界、60 点历史、无效输入、延迟阈值、双语文本和格式参数、短屏幕定位、弹出菜单外部尺寸 |
| 启用预览目录的六项视觉测试 | 全部通过，导出 176 张中英文、浅深色 PNG；包含新面板测试 136 张和已有视图测试 40 张 |
| `make spec-check` | 8 个变更全部通过严格校验 |
| `make graph` | 已同步当前源代码，并查询曲线、菜单容器、规则工具栏及导航的调用关系 |
| `git diff --check` | 通过；`.codegraph/` 和预览目录仍被忽略 |

本次中英文本各 571 个键，无重复键，格式参数一致。7 个真实核心测试和 1 个本地图标目录测试未启用；6 个视觉测试在常规运行中跳过后，以指定预览目录单独执行通过。

## Visual Review

预览目录为 `.build/ui-preview/`，总览图为 `ui-overview-zh-Hans.png`。预览使用独立配置、UserDefaults 与假核心，控制器固定为 `127.0.0.1:1`；窗口在后台渲染，不展示到屏幕，不启动或控制用户正在使用的核心。

目视核对范围包括：

- 五个页面及空状态；中文与英文、浅色与深色；长策略组与节点名称。
- 流量指标和曲线分层、系统代理 / TUN 开关位置与文字、提供商启停和用量、策略组延迟与测速中显示。
- 英文 Connections 完整显示；360pt 短面板滚动后，规则筛选区置顶且能显示完整规则行。
- 已应用规则的命中数与时间、仅文件状态；端口字段与维护按钮。
- 节点菜单选中、快 / 中 / 慢延迟、超时、未测量、历史开关与完整测量时间；内边距包含在 320pt 外部宽度中。
- 快捷规则、原位规则、应用分流、提供商五项操作、连接详情和策略组详情；长内容可滚动，底部操作固定可见。
- 减少透明度时使用的实色卡片分支。

规则预览数据使用 mihomo 解析后的逻辑表达式，确认原生文件与运行态确实对应，再检查命中统计；未绕过文件与运行态一致性判断。

## Limits

隐藏窗口中的原生开关和默认按钮可能呈现非活动灰色；以位置和状态文字确认其值。本次未启动打包 App 进行真实悬停、键盘、VoiceOver 或系统设置切换联调。SDK 的减少透明度环境值只读，预览检查同一实色背景分支，未修改系统设置。真实核心业务验收继续沿用 `DEVELOPMENT.md` 中的独立进程和临时工作目录流程。

## Native Menu Interaction Fix

2026-11-28 修复代理页策略组更多菜单的二级菜单被高频刷新撕毁的问题。流量概览订阅隔离到 `ProxyTrafficOverviewSection`；紧凑图标菜单改为点击时构建原生 `NSMenu`，支持动作、勾选开关、二级菜单、分隔线、禁用状态和动作回调；菜单绑定锚点视图并按 flipped 坐标定位，保留宿主外观与局部坐标体系；禁用态破坏性项交给系统置灰；窗口抑制放行系统菜单窗口。

| 检查 | 结果 |
| --- | --- |
| `swift build` | 通过，无编译警告 |
| `swift test` | 100 项测试通过，23 个套件；可选真实核心与预览测试按环境跳过 |
| `NativePanelPresentationTests` | 新增菜单构建、勾选状态、禁用项、二级菜单、动作回调、破坏性项颜色、锚点坐标和窗口抑制测试，全部通过 |
| `PanelDiagnosticsAndGroupsTests` | 通过 |
| `ProxyPanelToolsTests` | 通过 |
| `make spec-check` | 10 个变更全部通过严格校验 |
| `make graph` | 已同步，查询 `CompactIconMenu` 与 `ProxyTabView` 的调用关系 |
| SwiftFormat / SwiftLint | 已对改动文件与 `HEAD` 基线比较，无新增规则问题；仓库原有的格式告警未在本次扩大 |

改动文件：`ProxyTabView.swift`、`MenuBarCommonViews.swift`、`ProxyProvidersAndGroupsView.swift`、`ConnectionsTabView.swift`、`AppDelegate.swift`、`NativePanelPresentationTests.swift`。未提交 `.codegraph/`，未启动或操作用户运行中的 mihomo 核心。

## Compact Proxy Toggle Cards

2026-11-28 按用户确认的「方案 B（去冗余状态字极简双列卡片）」优化代理页系统代理与 TUN 开关卡片。`QuickToggleTile` 改为单排横向卡片：左侧 24pt 图标，中间 12pt semibold 单行标题与可选副行，右侧 mini 原生开关；水平内边距 8pt、垂直内边距 7pt，文字块最小高度 30pt。去除常驻「已开启 / 已关闭」文案，副行只显示「正在应用」、远程作用域或协议栈菜单。开启态使用主题色轻底染（浅色 0.055、深色 0.10）和细描边（浅色 0.25、深色 0.34），减少透明度时底染加深并依靠实色卡片背景保持可读；关闭态维持中性卡片。双卡间距从 10pt 收紧到 8pt，失败提示条保留在两卡下方。

TUN 协议栈菜单保持 10pt 等宽文本与小箭头、独立点击热区、协议栈选项、mips 版本禁用、悬浮提示与辅助功能标签。由于 macOS borderless 菜单样式会把 `Image` 图标移到标签前，箭头改用文本字符以保持在 `system` 之后。

| 检查 | 结果 |
| --- | --- |
| `swift build` | 通过，无编译警告 |
| `swift test` | 101 项测试、23 个套件全部通过；可选真实核心与预览测试按环境跳过 |
| `NativePanelPresentationTests` | 12 项通过，新增 `NSHostingView` 布局回归：单行与双行卡片均为 44pt 且高度差小于 0.5pt |
| `PanelDiagnosticsAndGroupsTests` | 4 项通过 |
| `ProxyPanelToolsTests` | 5 项通过 |
| `make spec-check` | 10 个变更全部通过严格校验 |
| 代理页视觉预览 | `CLASHBAR_TEST_RENDER_DIR=.build/ui-preview-toggle` 通过；核对中英文、浅深色四张代理页，双卡等高、标题单行、协议栈副行与开启态染色正常 |
| `git diff --check` | 通过 |

改动文件：`AppPresentationComponents.swift`、`ProxyTabView.swift`、`NativePanelPresentationTests.swift`、`spec.md`、`design.md`、`tasks.md`、`validation.md`。预览输出位于被忽略的 `.build/ui-preview-toggle/`。未提交 `.codegraph/`，未启动或操作用户运行中的 mihomo 核心，保留上一轮原生二级菜单改动。

限制：隐藏窗口中的原生开关可能呈现非活动灰色，开关值以卡片染色和辅助功能状态为准；减少透明度分支未在系统设置中实际切换，仅核对实色背景路径；「正在应用」与远程作用域副行共用同一行布局，未单独导出截图。

## Nested Group Selection in Node Menus

2026-11-29，方案 A 复用运行态 `now` 链，类型表同时保留叶节点与组的类型。模拟控制器响应验证了 `URLTest` / `Selector` 能进入菜单、选择变化后链路随之更新、遇到循环不重复；空组和缺少 `now` 的组没有副行。没有改动选节点、测速或配置写入操作。

| 检查 | 结果 |
| --- | --- |
| `swift build` | 通过，0 个编译警告 |
| `swift test --filter 'NativePanelPresentationTests\|PanelDiagnosticsAndGroupsTests\|ProxyPanelToolsTests'` | 15 + 4 + 5 项全部通过；包含空链、叶节点、单层和多层链格式，以及实际菜单内两行的边界测量 |
| 菜单几何 | 在 320 × 260pt 上限的 `AttachedPopoverSurface` 内，DIRECT 和带超长链的 PROXY 分别高 40 / 46pt；两行均占水平 8…312pt，未溢出 |
| `swift test` | 23 个套件，104 项中 89 项执行通过，15 项按环境条件跳过，0 失败 |
| `CLASHBAR_TEST_RENDER_DIR=.build/ui-preview-nested-nodes swift test --filter NativePanelVisualTests` | 2 项通过，共导出 156 张 PNG；核对其中 8 张节点菜单图 |
| `make spec-check`、`git diff --check` | 10 个变更全部通过严格校验，无空白错误 |
| CodeGraph | 已同步并查询链路解析与菜单行的调用关系，索引仍被忽略 |

预览位于 `.build/ui-preview-nested-nodes/`：`node-menu-{zh-Hans,en}-{light,dark}.png` 和 `node-menu-history-{zh-Hans,en}-{light,dark}.png`。HK 的 `URLTest` 和 PROXY 的 `Selector` 紧跟组名；两者的单层 / 多层副行均与标题起点对齐。DIRECT 与普通长节点名保持单行。开启历史后链路与延迟条仍分列；HK 测速中显示的测量时间未遮挡副行。

测试使用隔离夹具，未启动或操作用户的 mihomo 核心。未在运行中的 App 上手动触发悬停提示或 VoiceOver 朗读；预览中的测速中状态仅验证与悬停共用的测量时间布局。

## Live Row Context Menus

2026-11-29，连接、日志与规则行改为在上下文点击当刻创建原生菜单快照，不暂停列表刷新。三页沿用原有目标解析和编辑入口，打开的菜单不再依赖 SwiftUI 行的生命周期。

| 检查 | 结果 |
| --- | --- |
| `swift build` | 通过，0 个编译警告 |
| `swift test --filter 'NativePanelPresentationTests\|QuickRoutingRuleTests\|NativeRuleViewModelTests\|RoutingDiagnosticsTests\|ApplicationRoutingTests'` | 设置 `CLASHBAR_TEST_RENDER_DIR=.build/row-context-previews`，7 个套件的 55 项全部执行通过（包括 3 个可选渲染测试），0 个编译警告 |
| `NativePanelPresentationTests` | 新增 5 项：只读项、图标、提示与分隔线；本地启用/禁用快照和选中目标回调；远程限制和空目标；上下文事件判定；隐藏窗口中普通点击命中原按钮、右键和 Control + 左键按需读取最新快照 |
| `swift test` | 常规环境下 23 个套件，109 项中 94 项执行通过，15 项环境可选测试跳过，0 失败 |
| `make spec-check`、`git diff --check` | 10 个变更全部通过严格校验，无空白错误 |

另在隐藏的 `NSHostingView` 中使用进程内 AppKit 事件队列核对真实窗口的命中路径：右键、Control + 左键命中覆盖层，普通左键和鼠标移动不命中。没有启动打包 App 或在用户会话中手动跟踪弹出菜单，未启动或操作 mihomo 核心。

## Proxy port disclosure

2026-11-30，设置页端口卡片改为混合端口置顶，HTTP / SOCKS 与透明监听分开呈现。只适配输入框与展示，不改变原生 PATCH、自动保存防抖或回车提交。

| 检查 | 结果 |
| --- | --- |
| `swift build` | 通过，0 个编译警告 |
| `swift test --filter NativePanelPresentationTests` | 25 项通过，含双语键与格式参数匹配、5 项新增端口测试；覆盖共用双方或仅一方、仅透明端口隐藏、无可折叠行、焦点行与草稿、边界值、清空后的实际 PATCH 整数 `0` 与非法值拒绝 |
| `swift test` | 23 个套件共 114 项：99 项执行通过，15 项按环境跳过，0 失败 |
| `CLASHBAR_TEST_RENDER_DIR=.build/ui-preview-ports swift test --filter NativePanelVisualTests` | 2 项执行通过，输出 164 张 PNG；其中本次核对 3 种端口场景 × 2 种语言 × 2 种外观，共 12 张 |
| `make spec-check`、`git diff --check` | 10 个变更全部通过严格校验，无空白错误 |

预览目录：`.build/ui-preview-ports/`。`scrolled-system-{zh-Hans,en}-{light,dark}.png` 默认仅显示混合端口；`scrolled-system-http-…` 同时显示独立 HTTP 7891，摘要仅提示 SOCKS 共用 7890；`scrolled-system-expanded-…` 中两个共用提示、透明代理说明、两个未启用提示以及下方维护操作均完整可见。

预览使用隔离夹具和假核心，未启动或操作用户核心。减少透明度沿用已存在的实色卡片背景；未切换用户系统外观设置或手动调用 VoiceOver。

## High & Medium Priority Interaction Polish

2026-11-30，集中落地七项高、中优先级交互优化：统一 Sheet 外部点击关闭拦截（覆盖全部模态弹窗）、剩余三处 SwiftUI `.contextMenu` 全量迁移为 `.nativeContextMenu` 并在右键菜单跟踪期间保护附属弹窗、策略组节点超 12 个时顶部固定搜索框与自动定位选中节点、共用 `filterTextField` 一键清空与三页空筛选态「重置筛选」、连接与日志页「暂停 / 恢复实时刷新」冻结快照、规则页分组模式筛选自动展开与原状态恢复，以及状态栏右键快捷菜单与面板 `Esc` / `⌘1`–`⌘5` / `⌘F` 快捷键。

| 检查 | 结果 |
| --- | --- |
| `swift build` | 通过，0 个编译警告 |
| `swift test --filter NativePanelPresentationTests` | 31 项通过，含 6 项新增测试：外部点击拦截、面板快捷键路由、状态栏快捷菜单、大策略组节点搜索与面板尺寸、连接/日志暂停冻结快照、规则分组筛选自动展开与恢复；双语键与格式参数检查通过 |
| `swift test` | 23 个套件共 120 项：全部通过（可选真实核心与预览测试按环境跳过），0 失败 |
| `make spec-check`、`git diff --check` | 10 个变更全部通过严格校验，无空白错误 |
| CodeGraph | 已同步 13 个变更文件，索引 `.codegraph/` 保持忽略 |
| 残余 `.contextMenu` 检查 | `Sources/ClashBar/Views/` 中为 0 处 |

## Full UI & Interaction Polish

2026-11-30，完成全套 9 项 UI 与交互细节优化：标题栏 WebUI / 浏览器快捷分流图标统一为 18pt `compactIconButton`；设置页下拉与头部机器切换改为点击展开（`opensOnHover: false`），策略组保留悬停展开；规则表头与数据列按可编辑态和分组模式对齐；远程机器管理迁移至 `ModalSheetContainer`，补齐删除确认和编辑页测试连接；策略组详情修正节点列表标题、补齐悬停/选中样式与整行点击切换；连接/日志页暂停态移至控制卡内提示条并带一键恢复，补充连接 120 条上限提示、日志清空确认、筛选日志复制与代理页连接数点击直达连接页；系统代理绕过列表展示未保存标签并高亮保存按钮；新建规则、提供商和策略组自动聚焦首输入框；剪贴板复制统一弹出轻量 `StatusItemBanner` 反馈。

| 检查 | 结果 |
| --- | --- |
| `swift build` | 通过，0 个编译警告 |
| `swift test` | 23 个套件共 123 项全部通过（含 3 项新增单测：统一复制反馈与筛选日志复制、系统代理绕过未保存检测、远程机器管理 Sheet 尺寸），0 失败 |
| `make spec-check`、`git diff --check` | 10 个变更全部通过严格校验，无空白错误 |
| CodeGraph | 已同步最新变更，索引 `.codegraph/` 保持忽略 |
| 本地安装包 | `dist/ClashBar-0.3.7-apple-silicon-local-239.dmg`（`BUILD_NUMBER=239`，复用内置 `mihomo.gz`，SHA-256 校验通过） |

## Pixel-Level UI Audit Refinements

2026-12-01，基于实际渲染预览图目视核对并修复 5 项像素级 UI 细节：规则页搜索框独占一行完整展示中英文占位符，并将列头并入吸顶 `tabControlCard` 消除双层圆角套壳；代理提供者订阅用量条与右侧操作区右缘对齐；连接页协议与排序按钮使用紧凑标签消除英文截断，放宽时钟/代理链图标间距并将行尾关闭按钮改为悬停浮层使左右留白对称、完整展示 `streaming.example.com` 等较长域名；设置页开关/菜单行支持 `showsDivider` 消除远程模式核心设置卡片末行多余底线。

| 检查 | 结果 |
| --- | --- |
| `swift build` & Release 构建 | 通过，0 个编译警告 |
| `swift test` | 23 个套件共 123 项全部通过（含中英文双语键与格式参数校验），0 失败 |
| `CLASHBAR_TEST_RENDER_DIR=.build/ui-audit-after swift test --filter NativePanelVisualTests` | 2 项通过；目视对比规则、连接、代理页中英文浅深色渲染图确认全部 5 项视觉瑕疵已消除 |
| `make spec-check`、`git diff --check` | 10 个变更全部通过严格校验，无空白错误 |
| CodeGraph | 已同步 6 个变更文件，索引 `.codegraph/` 保持忽略 |
| 本地安装包 | `dist/ClashBar-0.3.7-apple-silicon-local-240.dmg`（`BUILD_NUMBER=240`，复用内置 `mihomo.gz`，SHA-256 校验通过） |

## Native Settings Action Lists

2026-12-01，按方案 A 将系统维护卡片与配置管理卡片改为原生设置列表行。维护卡片使用四条 IconBadge 整行操作，Geo 胶囊覆盖默认、更新中、成功和失败状态，Finder 操作始终可用。配置管理卡片使用四条 32pt 整行操作，标题栏 Finder 链接改为带悬停提亮的浅色胶囊。两组行均使用独立 `@State` 悬停态、整行 plain button 点击热区和从 30pt 起始的缩进分隔线，尾行不显示分隔线。

| 检查 | 结果 |
| --- | --- |
| `swift build` | 通过，0 个编译警告 |
| `swift test --filter NativePanelPresentationTests` | 37 项通过；新增维护/配置动作元数据、Geo 四态、双语键及 31–32pt 行高回归 |
| `swift test` | 23 个套件共 126 项通过，可选真实核心与预览测试按环境跳过，0 失败 |
| `CLASHBAR_TEST_RENDER_DIR=.build/ui-preview-native-settings-rows swift test --filter NativePanelVisualTests` | 2 项通过，导出并核对维护卡片与配置管理卡片的中英文浅深色 PNG |
| `make spec-check` | 10 个变更全部通过严格校验 |
| CodeGraph | 已同步 5 个变更文件，核对 `SystemTabView`、`ConfigSwitcherMenu`、`MaintenanceActionRow` 与 `ConfigManagementActionRow` 影响，`.codegraph/` 保持忽略 |
| `git diff --check` | 通过 |
| 本地安装包 | `dist/ClashBar-0.3.7-apple-silicon-local-241.dmg`，22 MiB，arm64，版本 0.3.7（241） |
| SHA-256 | `9889ba47927d3dcba701cbd361a9b7218376952b83afac2919bbf5b7fe0082c7`，`shasum -a 256 -c` 与 `hdiutil verify` 均通过 |

预览位于 `.build/ui-preview-native-settings-rows/`。维护卡片中四条操作、尾行无分隔线、Geo 默认胶囊和 Finder 外部跳转提示正常，配置管理卡片中标题栏 Finder 胶囊和四条紧凑操作对齐。未启动或操作用户正在运行的 mihomo 核心。复用 `dist/preprocess/mihomo` 与 `dist/preprocess/ClashBar.icns`，包内图标哈希与预处理源一致，内置 `mihomo.gz` 通过 gzip 完整性检查。未提交 `.codegraph/`，未执行 `git commit` 或 `git push`。
