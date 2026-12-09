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
        case .schemas: return "词库与方案"
        case .appearance: return "外观与皮肤"
        case .habits: return "打字习惯与模糊音"
        case .apps: return "应用自动英文"
        case .backups: return "备份与补丁预览"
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

    // Navigation & Preview
    public var selectedPanel: SidebarPanel = .schemas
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
    public var baselinePatches: GeneratedPatchFiles

    // System catalogs
    public var installedFonts: [InstalledFontItem] = []
    public var scannedApps: [ScannedApplication] = []
    public var isScanningApps: Bool = false
    public var snapshots: [BackupSnapshot] = []

    // Installer & downloader state
    public var rimeIceSource: RimeIceDownloadSource = .njuMirror
    public var rimeIceCustomURL: String = RimeIceDownloadSource.customMirror.defaultURLString
    public var preserveCustomOnInstall: Bool = true
    public var isInstallingRimeIce: Bool = false
    public var rimeIceProgress: DownloadProgress?
    public var rimeIceStatusMessage: String?
    private var rimeIceDownloader: FileDownloader?

    public var wanxiangSource: WanxiangDownloadSource = .njuMirror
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

    public let backupManager: BackupManager

    public init(backupManager: BackupManager = BackupManager()) {
        self.backupManager = backupManager
        let envSandbox = SquirrelDeployService.environmentSandboxDirectory
        self.isLockedByEnvVar = (envSandbox != nil)

        var storedUISandbox: URL? = nil
        if envSandbox == nil,
           let savedPath = UserDefaults.standard.string(forKey: Self.sandboxDefaultsKey),
           !savedPath.isEmpty {
            storedUISandbox = URL(fileURLWithPath: savedPath).standardizedFileURL
        }
        self.uiSandboxOverride = storedUISandbox

        let resolvedDir = SquirrelDeployService.resolveTargetDirectory(uiSandboxOverride: storedUISandbox)
        self.targetRimeDir = resolvedDir

        let isSandbox = SquirrelDeployService.isSandboxDirectory(resolvedDir)
        self.diagnosis = RimeConfigManager.diagnoseEnvironment(rimeDir: resolvedDir, isSandbox: isSandbox)

        let loadedConfig = RimeConfigManager.loadConfig(from: resolvedDir)
        self.config = loadedConfig
        self.baselinePatches = RimeConfigManager.generatePatches(for: loadedConfig)
        self.snapshots = backupManager.listSnapshots()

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
        currentPatches != baselinePatches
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
        baselinePatches = RimeConfigManager.generatePatches(for: loaded)
        snapshots = backupManager.listSnapshots()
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

    // MARK: - Rime-Ice 1-Click Installer

    public func downloadAndInstallRimeIce() async {
        guard !isInstallingRimeIce else { return }
        let urlStr = (rimeIceSource == .customMirror)
            ? rimeIceCustomURL.trimmingCharacters(in: .whitespacesAndNewlines)
            : rimeIceSource.defaultURLString

        guard let url = URL(string: urlStr), url.scheme?.hasPrefix("http") == true else {
            showToast("请输入有效的 https:// 下载地址", isError: true)
            return
        }

        isInstallingRimeIce = true
        rimeIceProgress = nil
        rimeIceStatusMessage = "正在连接镜像源下载雾凇拼音 full.zip..."
        let downloader = FileDownloader()
        self.rimeIceDownloader = downloader

        defer {
            isInstallingRimeIce = false
            rimeIceDownloader = nil
        }

        do {
            let downloadedZip = try await downloader.download(from: url, suggestedFileName: "rime-ice-full.zip") { prog in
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

            reloadFromDisk()
            if config.primarySchemaID == "luna_pinyin_simp" || config.primarySchemaID == "luna_pinyin" {
                config.primarySchemaID = "rime_ice"
            }
            rimeIceStatusMessage = "✅ 雾凇拼音安装/更新完成！点击下方「保存并重新部署」即可生效。"
            showToast("✅ 雾凇拼音已部署就绪（原有词频 userdb 已完整保留）")
        } catch InstallerError.cancelled {
            rimeIceStatusMessage = "已取消下载。"
            showToast("已取消雾凇拼音下载")
        } catch {
            rimeIceStatusMessage = "❌ 安装失败：\(error.localizedDescription)"
            showToast("雾凇安装失败：\(error.localizedDescription)", isError: true)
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
                rimeIceStatusMessage = "✅ 本地雾凇压缩包导入成功！请点击「保存并重新部署」。"
                showToast("✅ 雾凇拼音本地导入成功")
            } catch {
                rimeIceStatusMessage = "❌ 导入失败：\(error.localizedDescription)"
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
            wanxiangStatusMessage = "✅ 万象离线语法模型已就绪并已自动开启语法重排！请点击「保存并重新部署」。"
            showToast("✅ 万象语法模型下载成功，已自动勾选启用")
        } catch InstallerError.cancelled {
            wanxiangStatusMessage = "已取消下载。"
            showToast("已取消万象语法模型下载")
        } catch {
            wanxiangStatusMessage = "❌ 下载失败：\(error.localizedDescription)"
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
                wanxiangStatusMessage = "✅ 本地万象语法模型导入成功并已开启！请点击「保存并重新部署」。"
                showToast("✅ 万象语法模型本地导入完成")
            } catch {
                wanxiangStatusMessage = "❌ 导入失败：\(error.localizedDescription)"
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
            showToast("✅ 已创建备份快照：\(snap.id)")
        } catch {
            showToast("创建备份失败：\(error.localizedDescription)", isError: true)
        }
    }

    public func restoreSnapshot(_ snapshot: BackupSnapshot) {
        do {
            try backupManager.restoreSnapshot(snapshot, to: targetRimeDir, createSafetySnapshot: true)
            reloadFromDisk()
            showToast("✅ 已恢复至备份快照 \(snapshot.id)（点击「保存并重新部署」通知鼠须管生效）")
        } catch {
            showToast("恢复快照失败：\(error.localizedDescription)", isError: true)
        }
    }

    public func deleteSnapshot(_ snapshot: BackupSnapshot) {
        do {
            try backupManager.deleteSnapshot(snapshot)
            snapshots = backupManager.listSnapshots()
            showToast("已删除旧快照 \(snapshot.id)")
        } catch {
            showToast("删除失败：\(error.localizedDescription)", isError: true)
        }
    }

    public func cloneToTempSandbox() {
        guard !isLockedByEnvVar else {
            showToast("当前由环境变量 SQUIRREL_MATE_RIME_DIR 锁定沙盒路径", isError: true)
            return
        }
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        let sandboxDir = appSupport.appendingPathComponent("SquirrelMate/SandboxRime").standardizedFileURL
        do {
            try SquirrelDeployService.cloneConfigToSandbox(from: targetRimeDir, to: sandboxDir)
            switchTargetDirectory(to: sandboxDir)
            showToast("🧪 已克隆并切换至安全测试沙盒目录")
        } catch {
            showToast("创建沙盒失败：\(error.localizedDescription)", isError: true)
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
            showToast("🧪 已切换至自定义沙盒目录：\(folder.lastPathComponent)")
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
