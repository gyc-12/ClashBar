import AppKit
import Foundation
import UniformTypeIdentifiers

@MainActor
extension AppViewModel {
    func seedBundledConfigIfNeeded() {
        let fileManager = FileManager.default
        let targetURL = workingDirectoryManager.configDirectoryURL
            .appendingPathComponent("ClashBar.yaml", isDirectory: false)

        if fileManager.fileExists(atPath: targetURL.path) {
            return
        }

        guard let bundledConfigURL = bundledDefaultConfigURL(fileManager: fileManager) else {
            return
        }

        do {
            let data = try Data(contentsOf: bundledConfigURL)
            try writeConfigData(data, to: targetURL)
        } catch {
            appendLog(
                level: "error",
                message: tr("log.config.import_local.failed", "ClashBar.yaml", error.localizedDescription))
        }
    }

    private func bundledDefaultConfigURL(fileManager: FileManager = .default) -> URL? {
        AppResourceBundleLocator.bundledConfigTemplateURL(fileManager: fileManager)
    }

    func selectConfigFile(named fileName: String) async {
        guard !isRemoteTarget, !isQuickRuleSaving else { return }
        guard let candidate = configService.availableConfigs.first(where: { $0.lastPathComponent == fileName }) else {
            appendLog(level: "error", message: tr("log.config.not_found", fileName))
            return
        }
        lifecycle.pendingSelection = candidate
        if coreActionState == .idle { await applyPendingSelection() }
    }

    func applyPendingSelection() async {
        guard coreActionState == .idle, let candidate = lifecycle.pendingSelection else { return }
        lifecycle.pendingSelection = nil
        guard canChangeMachineTarget, !isRemoteTarget, configService.availableConfigs.contains(candidate),
              FileManager.default.fileExists(atPath: candidate.path),
              candidate.resolvingSymlinksInPath().deletingLastPathComponent() == configService.configDirectory?.resolvingSymlinksInPath()
        else {
            appendLog(level: "error", message: tr("log.config.context_changed"))
            return
        }
        if processManager.isRunning, activeConfigURL != canonicalProviderPath(candidate) {
            await restartCore(trigger: .configSwitch, selecting: candidate)
        } else {
            commitSelection(candidate)
        }
    }

    func commitSelection(_ url: URL) {
        configService.selectConfig(url)
        _ = syncSelectedConfigSelection(configService.selectedConfig)
        syncConfigDisplayState()
        appendLog(level: "info", message: tr("log.config.selected", selectedConfigName))
    }

    func importLocalConfigFile() async {
        guard let configDirectory = ensureConfigDirectoryAvailable() else { return }

        self.prepareModalWindowPresentation()
        let panel = NSOpenPanel()
        self.configureModalWindow(panel)
        panel.title = tr("ui.quick.import_local_config")
        panel.directoryURL = configDirectory
        var allowedTypes: [UTType] = []
        if let yamlType = UTType(filenameExtension: "yaml") {
            allowedTypes.append(yamlType)
        }
        if let ymlType = UTType(filenameExtension: "yml"), !allowedTypes.contains(ymlType) {
            allowedTypes.append(ymlType)
        }
        if !allowedTypes.isEmpty {
            panel.allowedContentTypes = allowedTypes
        }
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false

        guard panel.runModal() == .OK, let sourceURL = panel.url else { return }
        guard let fileName = normalizedConfigFileName(sourceURL.lastPathComponent) else {
            appendLog(level: "error", message: tr("log.config.import.invalid_filename", sourceURL.lastPathComponent))
            return
        }

        let targetURL = configDirectory.appendingPathComponent(fileName, isDirectory: false)
        let isOverwrite = FileManager.default.fileExists(atPath: targetURL.path)
        guard !isOverwrite || self.confirmOverwriteConfig(named: fileName) else {
            appendLog(level: "info", message: tr("log.config.import.cancelled", fileName))
            return
        }

        do {
            _ = try await self.replaceNativeConfig(at: targetURL) {
                try await Task.detached(priority: .utility) { try Data(contentsOf: sourceURL) }.value
            }

            self.removeRemoteConfigSubscription(for: fileName)
            appendLog(level: "info", message: tr("log.config.import_local.success", fileName))

        } catch {
            appendLog(
                level: "error",
                message: tr("log.config.import_local.failed", fileName, self.configErrorText(error)))
        }
    }
}
