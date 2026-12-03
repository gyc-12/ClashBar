# 流量统计验证

验证环境为 Apple Silicon macOS，Swift 6 严格并发。采集测试使用构造的 `/connections` 快照，视图测试使用假核心和临时 SQLite 数据库。

| 检查 | 结果 |
| --- | --- |
| `swift build` | 通过，零编译警告，编译目标最低版本为 macOS 13 |
| `swift test` | 25 个套件共 142 项，0 失败，17 项可选真实核心或预览测试按环境跳过 |
| `swift test --filter TrafficStatisticsTests` | 8 项通过，含 200 条阈值刷盘和 30 秒定时刷盘的缩时用例 |
| `make graph` | 已同步 CodeGraph，核对策略入口、连接流调用关系、SQLite 查询以及 Sheet 守卫的使用位置 |
| `make spec-check` | 12 个变更全部通过严格校验 |
| `git diff --check` | 通过 |
| 双语资源 | 两份 `Localizable.strings` 均通过 `plutil -lint`。统计模块新增 35 个键，格式化占位符一致，两份文件均无重复键 |
| `CLASHBAR_TEST_RENDER_DIR="$PWD/.build/ui-preview" swift test --filter renderTrafficStatisticsForVisualReview` | 通过。导出 8 张中文、英文、浅色、深色原生弹窗 PNG，核对汇总、堆叠柱图、排行、双向下钻和固定底栏 |

## 行为核对

- 采集队列按接收顺序处理完整快照。计数回落时按当前计数重新起算，连接消失会释放基线。用例验证了 155 条连接的原始载荷与 UI 保留 120 条的差异。
- SQLite 事务保证小时滚存、删除和批次写入的原子性。用例覆盖 7 天边界、90 天过期清理、滚存前后相同日期的双粒度求和、非整点时区和半小时夏令时切换。
- 「今天」显示以当前小时结束的 24 个小时桶。近 7 天和近 30 天按本地日历补齐。报表和下钻查询先刷盘并保留活跃连接基线，清空时仅删除当前目标的持久化及缓冲记录，并继续按现有基线统计后续增量。
- 面板隐藏或非实时连接页时，开关控制 2.5 秒后台采样。代理和连接页使用 1 秒间隔。测试核对了隐藏面板时采集入账且连接列表未更新，以及弹窗守卫和当前目标 ID。
- 原生预览保存在 `.build/ui-preview/traffic-statistics/`。预览从实际 SQLite 查询加载数据并展开排行下钻。验证期间未启动打包应用或连接用户运行中的 mihomo，鼠标悬停及清空确认未在已安装应用内手动操作。

## 本地安装包

- `dist/ClashBar-0.3.7-apple-silicon-local-243.dmg`，共 23,417,389 字节。包内版本为 `0.3.7`，构建号为 `243`，主程序与辅助程序均为 `arm64`。
- 打包复用 `dist/preprocess/mihomo` 与 `dist/preprocess/ClashBar.icns`。包内图标及解压后的 `mihomo.gz` 均与对应预处理文件逐字节一致，`codesign --verify --deep --strict` 通过。
- `shasum -a 256 -c` 与 `hdiutil verify` 均通过。SHA-256 为 `f36c84afedd5de9fd916dadf742e49986091a1bc0356200a321da2aab6732657`。打包脚本在当前 macOS 上输出 `hdiutil create` 命令弃用提示。
- `.codegraph/` 为已忽略的本地索引。本次未执行 `git commit` 或 `git push`。
