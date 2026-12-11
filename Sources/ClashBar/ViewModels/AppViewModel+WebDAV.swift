import Foundation

@MainActor
extension AppViewModel {
    func captureWebDAVBackup() async throws -> WebDAVBackup {
        guard !isRemoteTarget, !isQuickRuleSaving, let directory = configService.configDirectory else { throw QuickRuleError.contextChanged }
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "development"
        let host = ProcessInfo.processInfo.hostName
        return try await Task.detached(priority: .utility) {
            try WebDAVBackupStore().capture(directory: directory, appVersion: version, hostName: host)
        }.value
    }

    func restoreWebDAVBackup(_ backup: WebDAVBackup, directory: URL) async throws -> URL {
        guard !isRemoteTarget, !isQuickRuleSaving, !isCoreActionProcessing, !isCoreSettingSyncing, !isTunSyncing,
              configService.configDirectory == directory else { throw QuickRuleError.contextChanged }
        isQuickRuleSaving = true
        defer {
            isQuickRuleSaving = false
            reloadConfigFileList()
        }
        let running = processManager.status
        let active = appliedProviderConfig?.url ?? defaults.string(forKey: lastSuccessfulConfigPathKey).map { canonicalProviderPath(URL(fileURLWithPath: $0)) }
        var client: MihomoAPIService?, updated = "", previous = "", activeChange: WebDAVBackupStore.Change?
        var issuedReload = false
        let safety = try await WebDAVBackupStore().restore(backup, directory: directory, validate: { changes in
            guard self.processManager.isRunning, let change = changes.first(where: { self.canonicalProviderPath($0.url) == active }),
                  let original = change.original else { return }
            let edit = NativeRuleEdit(configURL: change.url, originalConfig: original, targetURL: change.url, originalData: original,
                                      updatedData: change.updated, provider: nil)
            let staged = try self.quickRuleService.validationFiles(for: edit)
            defer { for url in staged.files { try? FileManager.default.removeItem(at: url) } }
            try await self.processManager.validateConfig(configPath: staged.config.path)
            let api = try self.clientOrThrow()
            let runtime: [String: JSONValue] = try await api.request(.getConfigs)
            guard self.processManager.status == running, !self.isRemoteTarget, self.configService.configDirectory == directory else { throw QuickRuleError.contextChanged }
            updated = try self.quickRuleService.reloadPayload(change.updated, runtime: runtime)
            previous = try self.quickRuleService.reloadPayload(original, runtime: runtime)
            client = api; activeChange = change
        }, didWrite: acknowledgeQuickRuleConfigWrite, apply: {
            guard let client else { return }
            guard self.processManager.status == running, !self.isRemoteTarget else { throw QuickRuleError.contextChanged }
            issuedReload = true
            try await client.requestNoResponse(.putConfigs(force: false, path: "", payload: updated))
        }, restoreRuntime: {
            if let client, issuedReload { try await client.requestNoResponse(.putConfigs(force: false, path: "", payload: previous)) }
        })
        if let activeChange { rememberAppliedProviderConfig(url: activeChange.url, data: activeChange.updated) }
        return safety
    }
}
