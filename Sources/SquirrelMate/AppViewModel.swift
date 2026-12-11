import Foundation
import SwiftUI
import AppKit
import Observation
import SquirrelMateCore

public enum SidebarPanel: String, CaseIterable, Identifiable, Sendable {
    case schemas
    case appearance
    case habits
    case apps
    case backups

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .schemas: return "快速开始"
        case .appearance: return "外观皮肤"
        case .habits: return "打字习惯"
        case .apps: return "自动英文"
        case .backups: return "备份与高级"
        }
    }

    public var subtitle: String {
        switch self {
        case .schemas: return "雾凇 · 万象 · 全双拼"
        case .appearance: return "精选皮肤 · 霞鹜文楷"
        case .habits: return "候选数 · 模糊音 · 纠错"
        case .apps: return "终端与 IDE 自动英文"
        case .backups: return "YAML Diff · 时光机沙盒"
        }
    }

    public var iconName: String {
        switch self {
        case .schemas: return "sparkles.rectangle.stack"
        case .appearance: return "paintpalette"
        case .habits: return "keyboard"
        case .apps: return "app.badge.checkmark"
        case .backups: return "clock.arrow.circlepath"
        }
    }
}

public struct PreviewTestPreset: Identifiable, Equatable, Sendable {
    public var id: String { preedit }
    public let label: String
    public let preedit: String
    public let candidates: [String]

    public static let all: [PreviewTestPreset] = [
        PreviewTestPreset(
            label: "好神奇",
            preedit: "hao shen qi",
            candidates: ["好神奇", "毫升", "好生", "豪盛", "好深", "号神", "好审", "浩森", "耗神"]
        ),
        PreviewTestPreset(
            label: "鼠须管伴侣",
            preedit: "shu xu guan",
            candidates: ["鼠须管", "输血管", "数学观", "树血管", "书序官", "属虚构", "束脩馆", "熟习惯", "数序观"]
        ),
        PreviewTestPreset(
            label: "雾凇拼音",
            preedit: "wu song pin yin",
            candidates: ["雾凇拼音", "武松拼音", "吴淞拼音", "无讼拼音", "五诵拼音", "物送拼音", "务实拼音", "吾诵拼音", "悟松拼音"]
        )
    ]
}

@MainActor
@Observable
public final class AppViewModel {
    private static let sandboxDefaultsKey = "SquirrelMate.UISandboxPath"
    private static let onboardingDismissedKey = "SquirrelMate.OnboardingDismissed"
    private static let autoDeployKey = "SquirrelMate.AutoDeployOnChange"
    private static let iCloudSyncKey = "SquirrelMate.UseICloudSync"
    private static let autoCleanSandboxKey = "SquirrelMate.AutoCleanSandboxOnQuit"

    // Navigation & Preview
    public var selectedPanel: SidebarPanel = .schemas
    public var showBeginnerGuide: Bool = !UserDefaults.standard.bool(forKey: "SquirrelMate.OnboardingDismissed")
    public var autoDeployOnChange: Bool = UserDefaults.standard.bool(forKey: "SquirrelMate.AutoDeployOnChange") {
        didSet { UserDefaults.standard.set(autoDeployOnChange, forKey: Self.autoDeployKey) }
    }
    public var autoCleanSandboxOnQuit: Bool = (UserDefaults.standard.object(forKey: "SquirrelMate.AutoCleanSandboxOnQuit") as? Bool) ?? true {
        didSet { UserDefaults.standard.set(autoCleanSandboxOnQuit, forKey: Self.autoCleanSandboxKey) }
    }
    public var useICloudSync: Bool = UserDefaults.standard.bool(forKey: "SquirrelMate.UseICloudSync")
    private var autoDeployTask: Task<Void, Never>?
    public var previewDarkMode: Bool = false
    public var previewCollapsed: Bool = false
    public var previewPreedit: String = PreviewTestPreset.all[0].preedit
    public var previewCandidates: [String] = PreviewTestPreset.all[0].candidates

    // Target directory & sandbox state
    public var uiSandboxOverride: URL?
    public let isLockedByEnvVar: Bool
    public var targetRimeDir: URL
    public var diagnosis: EnvironmentDiagnosis

    // Core configuration state
    public var config: RimeConfigState
    public var baselineConfig: RimeConfigState
    public var baselinePatches: GeneratedPatchFiles

    // System catalogs
    public var installedFonts: [InstalledFontItem] = []
    public var scannedApps: [ScannedApplication] = []
    public var isScanningApps: Bool = false
    public var snapshots: [BackupSnapshot] = []
    public var profiles: [ConfigProfile] = []
    public var customPhrases: [CustomPhraseEntry] = []

    // Installer & downloader state
    public var selectedDictPackage: DictionaryPackageOption = .rimeIce {
        didSet {
            if dictUpdateCheckResult?.package != selectedDictPackage {
                dictUpdateCheckResult = nil
                dictUpdateCheckError = nil
            }
        }
    }
    public var rimeIceSource: RimeIceDownloadSource = .githubOfficial
    public var rimeIceCustomURL: String = RimeIceDownloadSource.customMirror.defaultURLString
    public var preserveCustomOnInstall: Bool = true
    public var isCheckingDictUpdate: Bool = false
    public var dictUpdateCheckResult: DictionaryUpdateCheckResult?
    public var dictUpdateCheckError: String?
    public var isInstallingRimeIce: Bool = false
    public var rimeIceProgress: DownloadProgress?
    public var rimeIceStatusMessage: String?
    private var rimeIceDownloader: FileDownloader?

    public var wanxiangSource: WanxiangDownloadSource = .githubOfficial
    public var wanxiangCustomURL: String = WanxiangDownloadSource.customMirror.defaultURLString
    public var isInstallingWanxiang: Bool = false
    public var wanxiangProgress: DownloadProgress?
    public var wanxiangStatusMessage: String?
    private var wanxiangDownloader: FileDownloader?

    // Deploy & Toast feedback
    public var isDeploying: Bool = false
    public var toastMessage: String?
    public var toastIsError: Bool = false
    private var toastDismissTask: Task<Void, Never>?

    public var backupManager: BackupManager
    public var profileStore: ProfileStore

    public init(backupManager: BackupManager? = nil, profileStore: ProfileStore? = nil) {
        let initialICloud = UserDefaults.standard.bool(forKey: Self.iCloudSyncKey) && CloudSyncPaths.isICloudDriveAvailable
        self.useICloudSync = initialICloud
        self.backupManager = backupManager ?? BackupManager(backupsRoot: CloudSyncPaths.backupsDirectory(useICloud: initialICloud))
        self.profileStore = profileStore ?? ProfileStore(fileURL: CloudSyncPaths.profilesFileURL(useICloud: initialICloud))
        let envSandbox = SquirrelDeployService.environmentSandboxDirectory
        self.isLockedByEnvVar = (envSandbox != nil)

        var storedUISandbox: URL? = nil
        let autoClean = (UserDefaults.standard.object(forKey: Self.autoCleanSandboxKey) as? Bool) ?? true
        if envSandbox == nil,
           let savedPath = UserDefaults.standard.string(forKey: Self.sandboxDefaultsKey),
           !savedPath.isEmpty {
            let candidate = URL(fileURLWithPath: savedPath).standardizedFileURL
            if autoClean && candidate.path == Self.managedTempSandboxDir.path {
                try? FileManager.default.removeItem(at: candidate)
                UserDefaults.standard.removeObject(forKey: Self.sandboxDefaultsKey)
            } else {
                storedUISandbox = candidate
            }
        }
        self.uiSandboxOverride = storedUISandbox

        let resolvedDir = SquirrelDeployService.resolveTargetDirectory(uiSandboxOverride: storedUISandbox)
        self.targetRimeDir = resolvedDir

        let isSandbox = SquirrelDeployService.isSandboxDirectory(resolvedDir)
        self.diagnosis = RimeConfigManager.diagnoseEnvironment(rimeDir: resolvedDir, isSandbox: isSandbox)

        let loadedConfig = RimeConfigManager.loadConfig(from: resolvedDir)
        self.config = loadedConfig
        self.baselineConfig = loadedConfig
        self.baselinePatches = RimeConfigManager.generatePatches(for: loadedConfig)
        self.snapshots = self.backupManager.listSnapshots()
        self.profiles = self.profileStore.loadProfiles()
        self.customPhrases = CustomPhraseStore.load(from: resolvedDir)

        // Match system appearance initially for preview
        let isDarkSystem = NSApp?.effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        self.previewDarkMode = isDarkSystem

        Task { @MainActor in
            self.installedFonts = FontHelper.scanInstalledFonts()
            await self.refreshScannedApps()
        }
    }

    // MARK: - Derived Properties

    public var isSandboxMode: Bool {
        SquirrelDeployService.isSandboxDirectory(targetRimeDir)
    }

    public var currentPatches: GeneratedPatchFiles {
        RimeConfigManager.generatePatches(for: config)
    }

    public var hasUnsavedChanges: Bool {
        config != baselineConfig
    }

    public var activePreviewScheme: RimeColorScheme {
        previewDarkMode ? config.activeDarkScheme : config.activeLightScheme
    }

    public var enabledAutoEnglishCount: Int {
        config.appOptions.values.filter(\.asciiMode).count
    }

    // MARK: - Reload / Revert / Save & Deploy

    public func reloadFromDisk() {
        let isSandbox = SquirrelDeployService.isSandboxDirectory(targetRimeDir)
        diagnosis = RimeConfigManager.diagnoseEnvironment(rimeDir: targetRimeDir, isSandbox: isSandbox)
        let loaded = RimeConfigManager.loadConfig(from: targetRimeDir)
        config = loaded
        baselineConfig = loaded
        baselinePatches = RimeConfigManager.generatePatches(for: loaded)
        snapshots = backupManager.listSnapshots()
        customPhrases = CustomPhraseStore.load(from: targetRimeDir)
    }

    public func dismissBeginnerGuide() {
        showBeginnerGuide = false
        UserDefaults.standard.set(true, forKey: Self.onboardingDismissedKey)
    }

    public func scheduleAutoDeployIfNeeded() {
        guard autoDeployOnChange, hasUnsavedChanges, !isDeploying else { return }
        autoDeployTask?.cancel()
        autoDeployTask = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(1200))
            guard !Task.isCancelled, self.autoDeployOnChange, self.hasUnsavedChanges, !self.isDeploying else { return }
            await self.saveAndDeploy()
        }
    }

    public func setICloudSync(_ enabled: Bool) {
        if enabled && !CloudSyncPaths.isICloudDriveAvailable {
            showToast("未检测到已登录的 iCloud Drive，请在系统设置中先开启 iCloud 云盘。", isError: true)
            useICloudSync = false
            return
        }
        useICloudSync = enabled
        UserDefaults.standard.set(enabled, forKey: Self.iCloudSyncKey)
        backupManager = BackupManager(backupsRoot: CloudSyncPaths.backupsDirectory(useICloud: enabled))
        profileStore = ProfileStore(fileURL: CloudSyncPaths.profilesFileURL(useICloud: enabled))
        snapshots = backupManager.listSnapshots()
        profiles = profileStore.loadProfiles()
        showToast(enabled ? "已开启 iCloud Drive 同步" : "已切换回本地存储")
    }

    public func openSystemKeyboardSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.Keyboard-Settings.extension") {
            NSWorkspace.shared.open(url)
        }
    }

    public func openSquirrelInstallerDownload() {
        if let url = URL(string: "https://github.com/rime/squirrel/releases/latest") {
            NSWorkspace.shared.open(url)
        }
        showToast("已打开鼠须管官方下载页，下载 .pkg 双击安装即可")
    }

    public func copyActiveSkinYAMLToClipboard() {
        let scheme = activePreviewScheme
        let yaml = ThemeYAMLCodec.exportYAML(
            scheme: scheme,
            fontFace: config.fontFace,
            fontPoint: config.fontPoint,
            labelFontPoint: config.labelFontPoint,
            commentFontPoint: config.commentFontPoint,
            cornerRadius: config.cornerRadius,
            hilitedCornerRadius: config.hilitedCornerRadius,
            layout: config.candidateLayout,
            inlinePreedit: config.inlinePreedit
        )
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(yaml, forType: .string)
        showToast("已复制「\(scheme.name)」皮肤 YAML，可直接发给朋友或贴到社区分享")
    }

    public func importCommunitySkinYAML(_ rawText: String, applyToDark: Bool) throws {
        let imported = try ThemeYAMLCodec.importScheme(from: rawText)
        config.schemes[imported.id] = imported
        if applyToDark {
            config.darkSchemeID = imported.id
            previewDarkMode = true
        } else {
            config.lightSchemeID = imported.id
            previewDarkMode = false
        }
        if let ff = imported.fontFace {
            config.fontFace = ff
        }
        if let fp = imported.fontPoint {
            config.fontPoint = fp
        }
        config.cornerRadius = imported.cornerRadius
        config.hilitedCornerRadius = imported.hilitedCornerRadius
        showToast("已导入皮肤「\(imported.name)」，保存后生效")
    }

    public func revertUnsavedChanges() {
        reloadFromDisk()
        showToast("已恢复为磁盘当前配置")
    }

    public func saveAndDeploy() async {
        guard !isDeploying else { return }
        isDeploying = true
        defer { isDeploying = false }

        do {
            let patches = currentPatches
            let outcome = try await SquirrelDeployService.saveAndDeploy(
                patches: patches,
                to: targetRimeDir,
                backupManager: backupManager
            )
            // Reload baseline from freshly written disk files so Diff & unsaved indicator reset cleanly
            reloadFromDisk()
            showToast(outcome.userMessage, isError: false)
        } catch {
            showToast("保存失败：\(error.localizedDescription)", isError: true)
        }
    }

    // MARK: - Theme & Color Editing

    public func applyThemePair(_ pair: ThemePairPreset) {
        // Reset light/dark schemes to preset colors while keeping user's typography/layout
        config.schemes[pair.light.id] = pair.light
        config.schemes[pair.dark.id] = pair.dark
        config.lightSchemeID = pair.light.id
        config.darkSchemeID = pair.dark.id
        config.cornerRadius = pair.light.cornerRadius
        config.hilitedCornerRadius = pair.light.hilitedCornerRadius
    }

    public func resetActiveSchemeColorsToPreset() {
        let id = previewDarkMode ? config.darkSchemeID : config.lightSchemeID
        if let preset = ThemePresets.allBuiltInSchemes[id] {
            config.schemes[id] = preset
            showToast("已重置 \(preset.name) 的默认配色")
        }
    }

    public func updateSchemeColor(forDark: Bool, mutate: (inout RimeColorScheme) -> Void) {
        let id = forDark ? config.darkSchemeID : config.lightSchemeID
        var scheme = config.schemes[id] ?? (forDark ? ThemePresets.wechatDark : ThemePresets.wechatLight)
        mutate(&scheme)
        config.schemes[id] = scheme
    }

    // MARK: - App Auto-English Actions

    public func refreshScannedApps() async {
        isScanningApps = true
        let apps = await AppScannerService.scanInstalledApps()
        scannedApps = apps
        isScanningApps = false
    }

    public func setAppAsciiMode(bundleID: String, enabled: Bool) {
        var opt = config.appOptions[bundleID] ?? PerAppOption(bundleID: bundleID)
        opt.asciiMode = enabled
        if !opt.asciiMode && !opt.noInline {
            config.appOptions.removeValue(forKey: bundleID)
        } else {
            config.appOptions[bundleID] = opt
        }
    }

    public func setAppNoInline(bundleID: String, enabled: Bool) {
        var opt = config.appOptions[bundleID] ?? PerAppOption(bundleID: bundleID)
        opt.noInline = enabled
        if !opt.asciiMode && !opt.noInline {
            config.appOptions.removeValue(forKey: bundleID)
        } else {
            config.appOptions[bundleID] = opt
        }
    }

    public func checkAllRecommendedDevTools() {
        var count = 0
        for app in scannedApps where AppScannerService.isRecommendedDevTool(bundleID: app.bundleID) {
            setAppAsciiMode(bundleID: app.bundleID, enabled: true)
            count += 1
        }
        // Also ensure core macOS Terminal & common dev bundle IDs are covered if user wants them ready
        if count == 0 {
            for bid in ["com.apple.Terminal", "com.googlecode.iterm2", "com.microsoft.VSCode", "com.google.antigravity", "com.todesktop.230313mzl4w4u92", "com.apple.dt.Xcode"] {
                setAppAsciiMode(bundleID: bid, enabled: true)
                count += 1
            }
        }
        showToast("已一键勾选 \(count) 款开发与终端工具自动切换英文")
    }

    public func pickCustomAppViaOpenPanel() {
        let panel = NSOpenPanel()
        panel.title = "选择需要默认使用英文输入的应用程序 (.app)"
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = true
        panel.allowedContentTypes = [.applicationBundle]
        panel.directoryURL = URL(fileURLWithPath: "/Applications")

        if panel.runModal() == .OK {
            var added = 0
            for url in panel.urls {
                if let scanned = AppScannerService.inspectAppBundle(at: url) {
                    if !scannedApps.contains(where: { $0.bundleID == scanned.bundleID }) {
                        scannedApps.insert(scanned, at: 0)
                    }
                    setAppAsciiMode(bundleID: scanned.bundleID, enabled: true)
                    added += 1
                }
            }
            if added > 0 {
                showToast("已添加并启用 \(added) 个应用")
            }
        }
    }

    public func addManualBundleID(_ rawBundleID: String) {
        let trimmed = rawBundleID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        setAppAsciiMode(bundleID: trimmed, enabled: true)
        showToast("已添加 Bundle ID: \(trimmed)")
    }

    // MARK: - Dictionary Update Check & 1-Click Installer

    public func checkDictionaryUpdate() async {
        guard !isCheckingDictUpdate, !isInstallingRimeIce else { return }
        let package = selectedDictPackage
        let source = rimeIceSource
        let dir = targetRimeDir

        isCheckingDictUpdate = true
        dictUpdateCheckError = nil
        rimeIceStatusMessage = nil
        defer { isCheckingDictUpdate = false }

        do {
            let result = try await DictionaryVersionService.checkForUpdates(
                package: package,
                source: source,
                rimeDir: dir
            )
            dictUpdateCheckResult = result
            switch result.status {
            case .upToDate:
                showToast("\(package.shortName)已是最新版本（\(result.remoteVersion)）")
            case .updateAvailable:
                showToast("发现 \(package.shortName) 新版本：\(result.remoteVersion)")
            case .unknownLocalVersion:
                showToast("远程最新版本：\(result.remoteVersion)")
            }
        } catch {
            dictUpdateCheckResult = nil
            dictUpdateCheckError = error.localizedDescription
            showToast(error.localizedDescription, isError: true)
        }
    }

    public func downloadAndInstallRimeIce() async {
        guard !isInstallingRimeIce else { return }
        let package = selectedDictPackage
        let urlStr = package.downloadURL(for: rimeIceSource, customURL: rimeIceCustomURL)

        guard let url = URL(string: urlStr), url.scheme?.hasPrefix("http") == true else {
            showToast("请输入有效的 https:// 下载地址", isError: true)
            return
        }

        let checkedRemote = (dictUpdateCheckResult?.package == package) ? dictUpdateCheckResult : nil

        isInstallingRimeIce = true
        rimeIceProgress = nil
        rimeIceStatusMessage = "正在连接镜像源下载\(package.shortName)..."
        let downloader = FileDownloader()
        self.rimeIceDownloader = downloader

        defer {
            isInstallingRimeIce = false
            rimeIceDownloader = nil
        }

        do {
            let downloadedZip = try await downloader.download(from: url, suggestedFileName: "\(package.rawValue)-full.zip") { prog in
                Task { @MainActor in
                    self.rimeIceProgress = prog
                    self.rimeIceStatusMessage = "正在下载：\(prog.formattedStatus)"
                }
            }
            defer { try? FileManager.default.removeItem(at: downloadedZip.deletingLastPathComponent()) }

            rimeIceStatusMessage = "正在解压校验并无损迁移用户词频与配置..."
            let targetDir = self.targetRimeDir
            let bkManager = self.backupManager
            let keepCustom = self.preserveCustomOnInstall

            _ = try await Task.detached(priority: .userInitiated) {
                try RimeInstallerService.installRimeIce(
                    fromZipURL: downloadedZip,
                    to: targetDir,
                    backupManager: bkManager,
                    preserveCustomYAMLs: keepCustom
                )
            }.value

            // Record installed dictionary version metadata for accurate future update checks
            let installedVersion = checkedRemote?.remoteVersion
                ?? DictionaryVersionService.detectLocalVersion(for: package, in: targetDir)
                ?? ""
            if !installedVersion.isEmpty {
                let meta = InstalledDictionaryMetadata(
                    packageID: package.rawValue,
                    version: installedVersion,
                    publishedDate: checkedRemote?.remotePublishedDate ?? DictionaryVersionService.extractNormalizedDate(from: installedVersion)
                )
                try? DictionaryVersionService.saveMetadata(meta, to: targetDir)
            }

            reloadFromDisk()
            if config.primarySchemaID == "luna_pinyin_simp" || config.primarySchemaID == "luna_pinyin" {
                config.primarySchemaID = "rime_ice"
            }
            dictUpdateCheckError = nil
            if let checked = checkedRemote {
                dictUpdateCheckResult = DictionaryUpdateCheckResult(
                    package: package,
                    localVersion: checked.remoteVersion,
                    remoteVersion: checked.remoteVersion,
                    remotePublishedDate: checked.remotePublishedDate,
                    releaseNotesURL: checked.releaseNotesURL,
                    status: .upToDate
                )
            } else {
                dictUpdateCheckResult = nil
            }
            rimeIceStatusMessage = "\(package.shortName)已安装，点击「保存并生效」完成部署。"
            showToast("\(package.shortName)已就绪")
        } catch InstallerError.cancelled {
            rimeIceStatusMessage = "已取消下载。"
            showToast("已取消下载")
        } catch {
            rimeIceStatusMessage = "安装失败：\(error.localizedDescription)"
            showToast("安装失败：\(error.localizedDescription)", isError: true)
        }
    }

    public func cancelRimeIceDownload() {
        rimeIceDownloader?.cancel()
    }

    public func importLocalRimeIceZip() {
        let panel = NSOpenPanel()
        panel.title = "选择本地已下载的雾凇拼音压缩包 (full.zip)"
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [.zip]

        guard panel.runModal() == .OK, let zipURL = panel.url else { return }

        isInstallingRimeIce = true
        rimeIceStatusMessage = "正在解压本地压缩包并迁移保留数据..."
        let targetDir = self.targetRimeDir
        let bkManager = self.backupManager
        let keepCustom = self.preserveCustomOnInstall

        Task {
            defer { isInstallingRimeIce = false }
            do {
                _ = try await Task.detached(priority: .userInitiated) {
                    try RimeInstallerService.installRimeIce(
                        fromZipURL: zipURL,
                        to: targetDir,
                        backupManager: bkManager,
                        preserveCustomYAMLs: keepCustom
                    )
                }.value
                reloadFromDisk()
                rimeIceStatusMessage = "本地词库已导入，点击「保存并生效」完成部署。"
                showToast("本地词库导入成功")
            } catch {
                rimeIceStatusMessage = "导入失败：\(error.localizedDescription)"
                showToast("导入失败：\(error.localizedDescription)", isError: true)
            }
        }
    }

    // MARK: - Wanxiang Offline Grammar Model Installer

    public func downloadAndInstallWanxiangGram() async {
        guard !isInstallingWanxiang else { return }
        let urlStr = (wanxiangSource == .customMirror)
            ? wanxiangCustomURL.trimmingCharacters(in: .whitespacesAndNewlines)
            : wanxiangSource.defaultURLString

        guard let url = URL(string: urlStr), url.scheme?.hasPrefix("http") == true else {
            showToast("请输入有效的 https:// 下载地址", isError: true)
            return
        }

        isInstallingWanxiang = true
        wanxiangProgress = nil
        wanxiangStatusMessage = "正在连接服务器下载万象离线语法大模型..."
        let downloader = FileDownloader()
        self.wanxiangDownloader = downloader

        defer {
            isInstallingWanxiang = false
            wanxiangDownloader = nil
        }

        do {
            let tempGram = try await downloader.download(
                from: url,
                suggestedFileName: RimeConfigManager.wanxiangGramFileName
            ) { prog in
                Task { @MainActor in
                    self.wanxiangProgress = prog
                    self.wanxiangStatusMessage = "正在下载：\(prog.formattedStatus)"
                }
            }
            defer { try? FileManager.default.removeItem(at: tempGram.deletingLastPathComponent()) }

            wanxiangStatusMessage = "正在写入 Rime 配置目录..."
            let targetDir = self.targetRimeDir
            try await Task.detached(priority: .userInitiated) {
                try RimeInstallerService.installWanxiangGram(fromLocalFileURL: tempGram, to: targetDir)
            }.value

            diagnosis = RimeConfigManager.diagnoseEnvironment(rimeDir: targetRimeDir, isSandbox: isSandboxMode)
            config.enableWanxiangGrammar = true
            wanxiangStatusMessage = "离线语法模型已就绪，点击「保存并生效」完成部署。"
            showToast("离线语法模型已下载并启用")
        } catch InstallerError.cancelled {
            wanxiangStatusMessage = "已取消下载。"
            showToast("已取消下载")
        } catch {
            wanxiangStatusMessage = "下载失败：\(error.localizedDescription)"
            showToast("下载失败：\(error.localizedDescription)", isError: true)
        }
    }

    public func cancelWanxiangDownload() {
        wanxiangDownloader?.cancel()
    }

    public func importLocalWanxiangGram() {
        let panel = NSOpenPanel()
        panel.title = "选择本地 wanxiang-lts-zh-hans.gram 语法模型文件"
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false

        guard panel.runModal() == .OK, let fileURL = panel.url else { return }

        isInstallingWanxiang = true
        wanxiangStatusMessage = "正在复制本地 .gram 模型文件..."
        let targetDir = self.targetRimeDir

        Task {
            defer { isInstallingWanxiang = false }
            do {
                try await Task.detached(priority: .userInitiated) {
                    try RimeInstallerService.installWanxiangGram(fromLocalFileURL: fileURL, to: targetDir)
                }.value
                diagnosis = RimeConfigManager.diagnoseEnvironment(rimeDir: targetRimeDir, isSandbox: isSandboxMode)
                config.enableWanxiangGrammar = true
                wanxiangStatusMessage = "离线语法模型已导入，点击「保存并生效」完成部署。"
                showToast("离线语法模型导入完成")
            } catch {
                wanxiangStatusMessage = "导入失败：\(error.localizedDescription)"
                showToast("导入失败：\(error.localizedDescription)", isError: true)
            }
        }
    }

    // MARK: - Backups & Sandbox Management

    public func createManualBackup() {
        do {
            let snap = try backupManager.createSnapshot(
                from: targetRimeDir,
                kind: .manual,
                note: "用户手动创建全量快照"
            )
            snapshots = backupManager.listSnapshots()
            showToast("已创建备份：\(snap.id)")
        } catch {
            showToast("创建备份失败：\(error.localizedDescription)", isError: true)
        }
    }

    public func restoreSnapshot(_ snapshot: BackupSnapshot) {
        do {
            try backupManager.restoreSnapshot(snapshot, to: targetRimeDir, createSafetySnapshot: true)
            reloadFromDisk()
            showToast("已恢复备份 \(snapshot.id)，保存后生效")
        } catch {
            showToast("恢复快照失败：\(error.localizedDescription)", isError: true)
        }
    }

    public func deleteSnapshot(_ snapshot: BackupSnapshot) {
        do {
            try backupManager.deleteSnapshot(snapshot)
            snapshots = backupManager.listSnapshots()
            showToast("已删除备份")
        } catch {
            showToast("删除失败：\(error.localizedDescription)", isError: true)
        }
    }

    public func deleteAllSnapshots() {
        for snap in snapshots {
            try? backupManager.deleteSnapshot(snap)
        }
        snapshots = backupManager.listSnapshots()
        showToast("已清空全部备份")
    }

    // MARK: - Model Uninstall, Factory Reset, Custom Profiles & Phrases

    public func uninstallWanxiangGram() {
        do {
            let removed = try RimeInstallerService.uninstallWanxiangGram(in: targetRimeDir)
            config.enableWanxiangGrammar = false
            let isSandbox = SquirrelDeployService.isSandboxDirectory(targetRimeDir)
            diagnosis = RimeConfigManager.diagnoseEnvironment(rimeDir: targetRimeDir, isSandbox: isSandbox)
            if removed {
                showToast("已卸载离线语法模型并释放空间，点击「保存并生效」即可完成更新")
            } else {
                showToast("当前目录未安装离线语法模型")
            }
        } catch {
            showToast("卸载模型失败：\(error.localizedDescription)", isError: true)
        }
    }

    public func uninstallInstalledDictionary() {
        do {
            _ = try RimeInstallerService.uninstallDictionary(in: targetRimeDir, backupManager: backupManager)
            dictUpdateCheckResult = nil
            dictUpdateCheckError = nil
            reloadFromDisk()
            showToast("已卸载当前词库（已自动留存备份并保留你的个人词频）")
        } catch {
            showToast("卸载词库失败：\(error.localizedDescription)", isError: true)
        }
    }

    public func resetToFactoryDefaults() {
        _ = try? backupManager.createSnapshot(
            from: targetRimeDir,
            kind: .manual,
            note: "重置默认配置前自动备份"
        )
        snapshots = backupManager.listSnapshots()

        var fresh = RimeConfigState()
        fresh.primarySchemaID = diagnosis.rimeIceInstalled ? "rime_ice" : "luna_pinyin_simp"
        fresh.enableWanxiangGrammar = diagnosis.wanxiangGramInstalled
        fresh.baseRimeIceAlgebra = config.baseRimeIceAlgebra
        config = fresh
        showToast("已恢复为推荐初始配置（已自动留存备份），点击右下角「保存并生效」应用")
    }

    public func saveCurrentAsProfile(name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let newProfile = ConfigProfile(name: trimmed, from: config)
        var updated = profiles
        updated.insert(newProfile, at: 0)
        do {
            try profileStore.saveProfiles(updated)
            profiles = updated
            showToast("已保存配置预设「\(trimmed)」")
        } catch {
            showToast("保存预设失败：\(error.localizedDescription)", isError: true)
        }
    }

    public func applyProfile(_ profile: ConfigProfile) {
        profile.apply(to: &config)
        showToast("已载入预设「\(profile.name)」，点击右下角「保存并生效」应用")
    }

    public func deleteProfile(_ profile: ConfigProfile) {
        let updated = profiles.filter { $0.id != profile.id }
        do {
            try profileStore.saveProfiles(updated)
            profiles = updated
            showToast("已删除预设「\(profile.name)」")
        } catch {
            showToast("删除预设失败：\(error.localizedDescription)", isError: true)
        }
    }

    public func addCustomPhrase(text: String, code: String) {
        let cleanText = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanCode = code.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !cleanText.isEmpty && !cleanCode.isEmpty else { return }
        var updated = customPhrases
        updated.insert(CustomPhraseEntry(text: cleanText, code: cleanCode, weight: 100), at: 0)
        do {
            try CustomPhraseStore.save(updated, to: targetRimeDir)
            customPhrases = updated
            showToast("已添加自定义词条「\(cleanText)」，保存并生效后即可打出")
        } catch {
            showToast("写入 custom_phrase.txt 失败：\(error.localizedDescription)", isError: true)
        }
    }

    public func removeCustomPhrase(_ entry: CustomPhraseEntry) {
        let updated = customPhrases.filter { $0.id != entry.id }
        do {
            try CustomPhraseStore.save(updated, to: targetRimeDir)
            customPhrases = updated
            showToast("已移除词条「\(entry.text)」")
        } catch {
            showToast("更新 custom_phrase.txt 失败：\(error.localizedDescription)", isError: true)
        }
    }

    public static var managedTempSandboxDir: URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return appSupport.appendingPathComponent("SquirrelMate/SandboxRime").standardizedFileURL
    }

    public func createFreshEmptySandbox() {
        guard !isLockedByEnvVar else {
            showToast("当前由环境变量 SQUIRREL_MATE_RIME_DIR 锁定沙盒路径", isError: true)
            return
        }
        let sandboxDir = Self.managedTempSandboxDir
        let fm = FileManager.default
        do {
            if fm.fileExists(atPath: sandboxDir.path) {
                try fm.removeItem(at: sandboxDir)
            }
            try fm.createDirectory(at: sandboxDir, withIntermediateDirectories: true)
            switchTargetDirectory(to: sandboxDir)
            showToast("已创建空白测试沙盒")
        } catch {
            showToast("创建空白沙盒失败：\(error.localizedDescription)", isError: true)
        }
    }

    public func cloneToTempSandbox() {
        guard !isLockedByEnvVar else {
            showToast("当前由环境变量 SQUIRREL_MATE_RIME_DIR 锁定沙盒路径", isError: true)
            return
        }
        let sandboxDir = Self.managedTempSandboxDir
        do {
            try SquirrelDeployService.cloneConfigToSandbox(from: targetRimeDir, to: sandboxDir)
            switchTargetDirectory(to: sandboxDir)
            showToast("已克隆当前配置到测试沙盒")
        } catch {
            showToast("创建沙盒失败：\(error.localizedDescription)", isError: true)
        }
    }

    public func cleanupManagedSandboxOnQuitIfNeeded() {
        guard autoCleanSandboxOnQuit, !isLockedByEnvVar else { return }
        let tempPath = Self.managedTempSandboxDir.path
        if targetRimeDir.standardizedFileURL.path == tempPath {
            try? FileManager.default.removeItem(atPath: tempPath)
            UserDefaults.standard.removeObject(forKey: Self.sandboxDefaultsKey)
        }
    }

    public func pickCustomSandboxFolder() {
        guard !isLockedByEnvVar else {
            showToast("当前由环境变量 SQUIRREL_MATE_RIME_DIR 锁定沙盒路径", isError: true)
            return
        }
        let panel = NSOpenPanel()
        panel.title = "选择或新建用于隔离测试的沙盒 Rime 目录"
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false

        if panel.runModal() == .OK, let folder = panel.url {
            switchTargetDirectory(to: folder.standardizedFileURL)
            showToast("已切换至沙盒目录：\(folder.lastPathComponent)")
        }
    }

    public func switchBackToLiveDirectory() {
        guard !isLockedByEnvVar else {
            showToast("由环境变量 SQUIRREL_MATE_RIME_DIR 启动时无法切回正式目录，请直接双击应用正常启动。", isError: true)
            return
        }
        uiSandboxOverride = nil
        UserDefaults.standard.removeObject(forKey: Self.sandboxDefaultsKey)
        targetRimeDir = SquirrelDeployService.liveRimeDirectory
        reloadFromDisk()
        showToast("已切回正式目录 ~/Library/Rime")
    }

    private func switchTargetDirectory(to newDir: URL) {
        if newDir.standardizedFileURL.path == SquirrelDeployService.liveRimeDirectory.path {
            switchBackToLiveDirectory()
            return
        }
        uiSandboxOverride = newDir
        UserDefaults.standard.set(newDir.path, forKey: Self.sandboxDefaultsKey)
        targetRimeDir = newDir
        reloadFromDisk()
    }

    public func openRimeDirectoryInFinder() {
        try? FileManager.default.createDirectory(at: targetRimeDir, withIntermediateDirectories: true)
        NSWorkspace.shared.open(targetRimeDir)
    }

    public func openBackupsDirectoryInFinder() {
        try? FileManager.default.createDirectory(at: backupManager.backupsRoot, withIntermediateDirectories: true)
        NSWorkspace.shared.open(backupManager.backupsRoot)
    }

    public func diskFileContents(fileName: String) -> String {
        let url = targetRimeDir.appendingPathComponent(fileName)
        return (try? String(contentsOf: url, encoding: .utf8)) ?? ""
    }

    // MARK: - Toast Helper

    public func showToast(_ message: String, isError: Bool = false) {
        toastDismissTask?.cancel()
        withAnimation(.spring(duration: 0.25)) {
            toastMessage = message
            toastIsError = isError
        }
        toastDismissTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(4))
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: 0.25)) {
                self.toastMessage = nil
            }
        }
    }
}
