## 1. 修复与验证

- [x] 1.1 切机保留日志，隔离维护请求。
- [x] 1.2 分离 WebDAV 只读检查与持久化，修复日志筛选与计数。
- [x] 1.3 补充并运行隔离 Swift 测试。
- [x] 1.4 验证 Swift 构建和 OpenSpec。

## 验证结果

- `swift build`、`make spec-check`（22/22）、中英文 `plutil -lint` 和 `git diff --check` 通过。
- `swift test --no-parallel --filter 'panelSafety|WebDAVSyncTests|providerLoopStopsAtTargetChange|connectionsAndLogsPauseFreezesLiveUpdatesWhileAllowingLocalFiltering'`：3 个套件，13 项通过。
- 仅运行隔离测试，不启动真实核心，不操作真实 WebDAV、用户代理或钥匙串。
