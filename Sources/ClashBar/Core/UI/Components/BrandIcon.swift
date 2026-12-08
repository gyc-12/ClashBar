import AppKit

enum AppIconVariant: String, CaseIterable, Identifiable, Sendable {
    case obsidian
    case silver
    case sage
    case slate
    case sand
    case terracotta

    var id: Self { self }

    var assetName: String {
        switch self {
        case .obsidian: "BrandLogo"
        case .silver: "AppIconSilver"
        case .sage: "AppIconSage"
        case .slate: "AppIconSlate"
        case .sand: "AppIconSand"
        case .terracotta: "AppIconTerracotta"
        }
    }

    var fallbackFileName: String {
        switch self {
        case .obsidian: "logo.png"
        case .silver: "icon-silver.png"
        case .sage: "icon-sage.png"
        case .slate: "icon-slate.png"
        case .sand: "icon-sand.png"
        case .terracotta: "icon-terracotta.png"
        }
    }

    var titleKey: String {
        switch self {
        case .obsidian: "ui.settings.app_icon.obsidian"
        case .silver: "ui.settings.app_icon.silver"
        case .sage: "ui.settings.app_icon.sage"
        case .slate: "ui.settings.app_icon.slate"
        case .sand: "ui.settings.app_icon.sand"
        case .terracotta: "ui.settings.app_icon.terracotta"
        }
    }
}

@MainActor
enum BrandIcon {
    static let image: NSImage? = loadIcon(named: "BrandLogo", fallbackFileName: "logo.png")
    static let runImage: NSImage? = loadIcon(named: "BrandRun", fallbackFileName: "icon-run.png")
    static let sleepImage: NSImage? = loadIcon(named: "BrandSleep", fallbackFileName: "icon-sleep.png")
    static let tunImage: NSImage? = loadIcon(named: "BrandTun", fallbackFileName: "icon-tun.png")

    private static var cachedVariantImages: [AppIconVariant: NSImage] = [:]
    private(set) static var activeVariant: AppIconVariant = .obsidian

    static var activeImage: NSImage? {
        self.image(for: self.activeVariant) ?? self.image
    }

    static func image(for variant: AppIconVariant) -> NSImage? {
        if variant == .obsidian {
            return self.image
        }
        if let cached = self.cachedVariantImages[variant] {
            return cached
        }
        guard let loaded = self.loadIcon(named: variant.assetName, fallbackFileName: variant.fallbackFileName) else {
            return nil
        }
        self.cachedVariantImages[variant] = loaded
        return loaded
    }

    static func applyApplicationIcon(_ variant: AppIconVariant, syncBundleIcon: Bool = true) {
        self.activeVariant = variant
        let resolvedImage = self.image(for: variant) ?? self.image
        if let resolvedImage, let app = NSApp {
            app.applicationIconImage = resolvedImage
        }
        guard syncBundleIcon else { return }
        self.syncWritableAppBundleIcon(variant: variant, image: resolvedImage)
    }

    static func shouldSyncBundleIcon(bundleURL: URL, isWritable: Bool) -> Bool {
        bundleURL.pathExtension.lowercased() == "app" && isWritable
    }

    private static func syncWritableAppBundleIcon(variant: AppIconVariant, image: NSImage?) {
        let bundleURL = Bundle.main.bundleURL
        let bundlePath = bundleURL.path
        guard self.shouldSyncBundleIcon(
            bundleURL: bundleURL,
            isWritable: FileManager.default.isWritableFile(atPath: bundlePath))
        else {
            return
        }
        // Resetting to default (.obsidian) clears custom Finder icon metadata so the built-in .icns is used cleanly.
        let iconToSet: NSImage? = variant == .obsidian ? nil : image
        _ = NSWorkspace.shared.setIcon(iconToSet, forFile: bundlePath, options: [])
    }

    private static func loadIcon(named name: String, fallbackFileName: String) -> NSImage? {
        for bundle in AppResourceBundleLocator.candidateBundles() {
            if let image = bundle.image(forResource: NSImage.Name(name)) {
                return image
            }
        }

        if let image = NSImage(named: NSImage.Name(name)) {
            return image
        }

        let candidateRelativePaths = [
            "Assets.xcassets/\(name).imageset/\(fallbackFileName)",
            "Resources/Assets.xcassets/\(name).imageset/\(fallbackFileName)",
            fallbackFileName,
        ]

        for root in AppResourceBundleLocator.candidateResourceRoots() {
            for relativePath in candidateRelativePaths {
                let url = root.appendingPathComponent(relativePath, isDirectory: false)
                if let image = NSImage(contentsOf: url) {
                    return image
                }
            }
        }

        for bundle in AppResourceBundleLocator.candidateBundles() {
            for relativePath in candidateRelativePaths {
                let url = bundle.bundleURL.appendingPathComponent(relativePath, isDirectory: false)
                if let image = NSImage(contentsOf: url) {
                    return image
                }
            }
        }

        return nil
    }
}
