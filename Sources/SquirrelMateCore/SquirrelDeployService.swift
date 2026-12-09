import Foundation

public enum DeployOutcome: Equatable, Sendable {
    case deployedLive(snapshot: BackupSnapshot, exitCode: Int32)
    case savedToSandbox(snapshot: BackupSnapshot)
    case savedWithoutSquirrelBinary(snapshot: BackupSnapshot)

    public var userMessage: String {
        switch self {
        case .deployedLive(_, let code):
            if code == 0 {
                return "✅ 配置已保存并通知鼠须管重新部署生效！"
            } else {
                return "⚠️ 配置已写入，但鼠须管重载返回状态码 \(code)，可手动在顶部输入法菜单点击「重新部署」。"
            }
        case .savedToSandbox:
            return "🧪 已写入沙盒目录（沙盒隔离模式不触发系统鼠须管重载）"
        case .savedWithoutSquirrelBinary:
            return "✅ 配置已保存至 Rime 目录（未检测到鼠须管主程序，跳过自动重载）"
        }
    }
}

public enum SquirrelDeployService {
    public static let squirrelExecutablePath = "/Library/Input Methods/Squirrel.app/Contents/MacOS/Squirrel"

    public static var liveRimeDirectory: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Rime")
            .standardizedFileURL
    }

    public static var environmentSandboxDirectory: URL? {
        guard let raw = ProcessInfo.processInfo.environment["SQUIRREL_MATE_RIME_DIR"] else {
            return nil
        }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let expanded = (trimmed as NSString).expandingTildeInPath
        return URL(fileURLWithPath: expanded).standardizedFileURL
    }

    /// Resolves target Rime directory with strict priority:
    /// 1. `SQUIRREL_MATE_RIME_DIR` environment variable
    /// 2. User-chosen UI sandbox directory
    /// 3. Default `~/Library/Rime`
    public static func resolveTargetDirectory(uiSandboxOverride: URL? = nil) -> URL {
        if let envURL = environmentSandboxDirectory {
            return envURL
        }
        if let uiURL = uiSandboxOverride {
            return uiURL.standardizedFileURL
        }
        return liveRimeDirectory
    }

    public static func isSandboxDirectory(_ targetDir: URL, liveDir: URL = liveRimeDirectory) -> Bool {
        targetDir.standardizedFileURL.path != liveDir.standardizedFileURL.path
    }

    /// Atomically backs up current YAML configs, writes `patches`, and triggers `Squirrel --reload`
    /// ONLY when `targetDir` equals `liveDir` (never in sandbox mode!).
    public static func saveAndDeploy(
        patches: GeneratedPatchFiles,
        to targetDir: URL,
        backupManager: BackupManager,
        liveDir: URL = liveRimeDirectory,
        squirrelBinaryPath: String = squirrelExecutablePath,
        customReloadExecutor: (@Sendable () async throws -> Int32)? = nil
    ) async throws -> DeployOutcome {
        let standardizedTarget = targetDir.standardizedFileURL
        let isSandbox = isSandboxDirectory(standardizedTarget, liveDir: liveDir)

        // 1. Create lightweight config_patch backup before writing
        let snapshot = try backupManager.createSnapshot(
            from: standardizedTarget,
            kind: .configPatch,
            note: isSandbox ? "沙盒保存前自动快照" : "保存并部署前自动快照"
        )

        // 2. Atomically write all managed *.custom.yaml files
        try RimeConfigManager.writePatches(patches, to: standardizedTarget)

        // 3. STRICT SANDBOX GUARD: NEVER execute `Squirrel --reload` when operating on a sandbox directory!
        if isSandbox {
            return .savedToSandbox(snapshot: snapshot)
        }

        // 4. Live directory deployment
        if let customReloadExecutor {
            let code = try await customReloadExecutor()
            return .deployedLive(snapshot: snapshot, exitCode: code)
        }

        guard FileManager.default.isExecutableFile(atPath: squirrelBinaryPath) else {
            return .savedWithoutSquirrelBinary(snapshot: snapshot)
        }

        let exitCode = try await runSquirrelReload(binaryPath: squirrelBinaryPath)
        return .deployedLive(snapshot: snapshot, exitCode: exitCode)
    }

    /// Clones lightweight configuration files (`*.yaml` and `custom_phrase*.txt`) from `sourceDir` into `sandboxDir`
    /// for safe isolated experimentation without modifying `sourceDir`.
    public static func cloneConfigToSandbox(from sourceDir: URL, to sandboxDir: URL) throws {
        let fm = FileManager.default
        try fm.createDirectory(at: sandboxDir, withIntermediateDirectories: true)
        guard fm.fileExists(atPath: sourceDir.path),
              let items = try? fm.contentsOfDirectory(at: sourceDir, includingPropertiesForKeys: nil) else {
            return
        }

        for item in items {
            let name = item.lastPathComponent
            let shouldCopy = name.hasSuffix(".yaml") || (name.hasPrefix("custom_phrase") && name.hasSuffix(".txt"))
            guard shouldCopy else { continue }
            let dst = sandboxDir.appendingPathComponent(name)
            if fm.fileExists(atPath: dst.path) {
                try fm.removeItem(at: dst)
            }
            try fm.copyItem(at: item, to: dst)
        }
    }

    private static func runSquirrelReload(binaryPath: String) async throws -> Int32 {
        try await Task.detached(priority: .userInitiated) {
            let process = Process()
            process.executableURL = URL(fileURLWithPath: binaryPath)
            process.arguments = ["--reload"]
            try process.run()
            process.waitUntilExit()
            return process.terminationStatus
        }.value
    }
}
