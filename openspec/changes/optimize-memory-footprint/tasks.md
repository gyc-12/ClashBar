## 1. Implementation

- [x] 1.1 降采样品牌和文件图标，按屏幕缩放绘制状态栏位图
- [x] 1.2 限制策略组与连接文本缓存，完成面板和横幅的闲置回收
- [x] 1.3 设置 SQLite 页缓存并拆分全局命令状态

## 2. Validation

- [x] 2.1 补充尺寸、缓存清理、SQLite 配置及命令状态回归测试
- [x] 2.2 运行 `swift build`、`swift test`、`make spec-check`、`make graph` 与 `git diff --check`
- [x] 2.3 使用现有资源打包本地 arm64 DMG 并校验 SHA-256
