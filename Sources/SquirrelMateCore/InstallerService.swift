import Foundation

public enum RimeIceDownloadSource: String, CaseIterable, Identifiable, Sendable {
    case njuMirror
    case githubOfficial
    case customMirror

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .githubOfficial: return "GitHub 官方源"
        case .njuMirror: return "国内镜像（南大）"
        case .customMirror: return "自定义链接"
        }
    }

    public var defaultURLString: String {
        switch self {
        case .njuMirror:
            return "https://mirror.nju.edu.cn/github-release/iDvel/rime-ice/LatestRelease/full.zip"
        case .githubOfficial:
            return "https://github.com/iDvel/rime-ice/releases/latest/download/full.zip"
        case .customMirror:
            return "https://mirror.nju.edu.cn/github-release/iDvel/rime-ice/LatestRelease/full.zip"
        }
    }
}

public enum WanxiangDownloadSource: String, CaseIterable, Identifiable, Sendable {
    case njuMirror
    case githubOfficial
    case customMirror

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .githubOfficial: return "GitHub 官方源"
        case .njuMirror: return "国内镜像（南大）"
        case .customMirror: return "自定义链接"
        }
    }

    public var defaultURLString: String {
        switch self {
        case .njuMirror:
            return "https://mirror.nju.edu.cn/github-release/amzxyz/RIME-LMDG/LTS/wanxiang-lts-zh-hans.gram"
        case .githubOfficial:
            return "https://github.com/amzxyz/RIME-LMDG/releases/download/LTS/wanxiang-lts-zh-hans.gram"
        case .customMirror:
            return "https://ghfast.top/https://github.com/amzxyz/RIME-LMDG/releases/download/LTS/wanxiang-lts-zh-hans.gram"
        }
    }
}

public struct DownloadProgress: Equatable, Sendable {
    public let bytesReceived: Int64
    public let totalBytesExpected: Int64
    public let bytesPerSecond: Double

    public init(bytesReceived: Int64, totalBytesExpected: Int64, bytesPerSecond: Double) {
        self.bytesReceived = bytesReceived
        self.totalBytesExpected = totalBytesExpected
        self.bytesPerSecond = bytesPerSecond
    }

    public var fractionCompleted: Double? {
        guard totalBytesExpected > 0 else { return nil }
        return min(max(Double(bytesReceived) / Double(totalBytesExpected), 0.0), 1.0)
    }

    public var formattedStatus: String {
        let recvMB = Double(bytesReceived) / (1024.0 * 1024.0)
        let speedMB = bytesPerSecond / (1024.0 * 1024.0)
        let speedText = speedMB >= 0.1
            ? String(format: "%.1f MB/s", speedMB)
            : String(format: "%.0f KB/s", max(0, bytesPerSecond / 1024.0))
        if totalBytesExpected > 0 {
            let totalMB = Double(totalBytesExpected) / (1024.0 * 1024.0)
            return String(format: "%.1f / %.1f MB (%@)", recvMB, totalMB, speedText)
        } else {
            return String(format: "已下载 %.1f MB (%@)", recvMB, speedText)
        }
    }
}

public enum InstallerError: LocalizedError, Equatable, Sendable {
    case invalidURL(String)
    case httpError(Int)
    case cancelled
    case unzipFailed(String)
    case invalidRimeIceArchive
    case invalidGramFile(String)

    public var errorDescription: String? {
        switch self {
        case .invalidURL(let s):
            return "无效的下载链接：\(s)"
        case .httpError(let code):
            return "服务器返回 HTTP 错误码 \(code)，请尝试切换其他镜像源或使用本地文件导入。"
        case .cancelled:
            return "下载已取消。"
        case .unzipFailed(let msg):
            return "解压压缩包失败：\(msg)"
        case .invalidRimeIceArchive:
            return "压缩包校验未通过：未在压缩包内找到 default.yaml 及任何 *.schema.yaml 方案文件，请确认选择的是有效的 Rime 词库压缩包。"
        case .invalidGramFile(let msg):
            return "无效的语法模型文件：\(msg)"
        }
    }
}

// MARK: - Async Resumable/Cancellable File Downloader

public final class FileDownloader: NSObject, URLSessionDownloadDelegate, @unchecked Sendable {
    private let lock = NSLock()
    private var session: URLSession?
    private var task: URLSessionDownloadTask?
    private var continuation: CheckedContinuation<URL, Error>?
    private var progressHandler: (@Sendable (DownloadProgress) -> Void)?
    private var startTime: Date = Date()
    private var destinationTempURL: URL?

    public override init() {
        super.init()
    }

    public func download(
        from url: URL,
        suggestedFileName: String,
        onProgress: @escaping @Sendable (DownloadProgress) -> Void
    ) async throws -> URL {
        let destDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("SquirrelMateDownloads-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: destDir, withIntermediateDirectories: true)
        let destURL = destDir.appendingPathComponent(suggestedFileName)

        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { (cont: CheckedContinuation<URL, Error>) in
                lock.lock()
                self.continuation = cont
                self.progressHandler = onProgress
                self.startTime = Date()
                self.destinationTempURL = destURL

                let config = URLSessionConfiguration.default
                config.timeoutIntervalForRequest = 30
                config.timeoutIntervalForResource = 3600
                let urlSession = URLSession(configuration: config, delegate: self, delegateQueue: nil)
                self.session = urlSession

                var request = URLRequest(url: url)
                request.setValue("SquirrelMate/1.0 (macOS)", forHTTPHeaderField: "User-Agent")
                let dlTask = urlSession.downloadTask(with: request)
                self.task = dlTask
                lock.unlock()

                dlTask.resume()
            }
        } onCancel: {
            self.cancel()
        }
    }

    public func cancel() {
        lock.lock()
        let activeTask = task
        let activeSession = session
        let cont = continuation
        continuation = nil
        task = nil
        session = nil
        lock.unlock()

        activeTask?.cancel()
        activeSession?.invalidateAndCancel()
        cont?.resume(throwing: InstallerError.cancelled)
    }

    public func urlSession(
        _ session: URLSession,
        downloadTask: URLSessionDownloadTask,
        didWriteData bytesWritten: Int64,
        totalBytesWritten: Int64,
        totalBytesExpectedToWrite: Int64
    ) {
        lock.lock()
        let handler = progressHandler
        let elapsed = max(Date().timeIntervalSince(startTime), 0.05)
        lock.unlock()

        let speed = Double(totalBytesWritten) / elapsed
        handler?(
            DownloadProgress(
                bytesReceived: totalBytesWritten,
                totalBytesExpected: totalBytesExpectedToWrite,
                bytesPerSecond: speed
            )
        )
    }

    public func urlSession(
        _ session: URLSession,
        downloadTask: URLSessionDownloadTask,
        didFinishDownloadingTo location: URL
    ) {
        lock.lock()
        let cont = continuation
        let destURL = destinationTempURL
        continuation = nil
        task = nil
        self.session = nil
        lock.unlock()

        defer { session.finishTasksAndInvalidate() }

        guard let cont else { return }

        if let httpResp = downloadTask.response as? HTTPURLResponse,
           !(200..<300).contains(httpResp.statusCode) {
            cont.resume(throwing: InstallerError.httpError(httpResp.statusCode))
            return
        }

        guard let destURL else {
            cont.resume(throwing: InstallerError.unzipFailed("目标临时路径缺失"))
            return
        }

        do {
            if FileManager.default.fileExists(atPath: destURL.path) {
                try FileManager.default.removeItem(at: destURL)
            }
            try FileManager.default.moveItem(at: location, to: destURL)
            cont.resume(returning: destURL)
        } catch {
            cont.resume(throwing: error)
        }
    }

    public func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        guard let error else { return }
        lock.lock()
        let cont = continuation
        continuation = nil
        self.task = nil
        self.session = nil
        lock.unlock()

        session.invalidateAndCancel()

        if let nsErr = error as NSError?, nsErr.domain == NSURLErrorDomain && nsErr.code == NSURLErrorCancelled {
            cont?.resume(throwing: InstallerError.cancelled)
        } else {
            cont?.resume(throwing: error)
        }
    }
}

// MARK: - Atomic Rime-Ice & Wanxiang Gram Installer

public enum RimeInstallerService {
    /// Atomically installs/updates `rime-ice` from a local ZIP archive into `rimeDir` while creating a full backup
    /// and preserving `installation.yaml`, `user.yaml`, `*.userdb/`, `*.gram`, `custom_phrase*.txt`, and optionally `*.custom.yaml`.
    @discardableResult
    public static func installRimeIce(
        fromZipURL zipURL: URL,
        to rimeDir: URL,
        backupManager: BackupManager,
        preserveCustomYAMLs: Bool = true
    ) throws -> BackupSnapshot {
        let fm = FileManager.default
        let workDir = fm.temporaryDirectory.appendingPathComponent("SquirrelMateRimeIceStaging-\(UUID().uuidString)")
        let extractDir = workDir.appendingPathComponent("extracted")
        let preserveDir = workDir.appendingPathComponent("preserved")
        try fm.createDirectory(at: extractDir, withIntermediateDirectories: true)
        try fm.createDirectory(at: preserveDir, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: workDir) }

        // 1. Extract ZIP via /usr/bin/ditto -x -k
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/ditto")
        proc.arguments = ["-x", "-k", zipURL.path, extractDir.path]
        let errPipe = Pipe()
        proc.standardError = errPipe
        try proc.run()
        proc.waitUntilExit()
        guard proc.terminationStatus == 0 else {
            let errData = errPipe.fileHandleForReading.readDataToEndOfFile()
            let errMsg = String(data: errData, encoding: .utf8) ?? "exit \(proc.terminationStatus)"
            throw InstallerError.unzipFailed(errMsg.trimmingCharacters(in: .whitespacesAndNewlines))
        }

        // 2. Locate valid rime-ice payload root (supports flat zip or single top-level directory)
        guard let payloadRoot = findRimeIceRoot(in: extractDir) else {
            throw InstallerError.invalidRimeIceArchive
        }

        // 3. Create mandatory full safety backup before modifying rimeDir
        try fm.createDirectory(at: rimeDir, withIntermediateDirectories: true)
        let snapshot = try backupManager.createSnapshot(
            from: rimeDir,
            kind: .fullBeforeInstall,
            note: "一键安装/更新雾凇拼音前自动备份"
        )

        // 4. Stash protected user assets
        if let existingItems = try? fm.contentsOfDirectory(at: rimeDir, includingPropertiesForKeys: nil) {
            for item in existingItems {
                let name = item.lastPathComponent
                let shouldPreserve =
                    name == "installation.yaml"
                    || name == "user.yaml"
                    || name.hasSuffix(".userdb")
                    || name.hasSuffix(".gram")
                    || (name.hasPrefix("custom_phrase") && name.hasSuffix(".txt"))
                    || (preserveCustomYAMLs && name.hasSuffix(".custom.yaml"))

                if shouldPreserve {
                    let stashTarget = preserveDir.appendingPathComponent(name)
                    // Move (fast O(1) rename on same volume; fallback to copy if cross-volume)
                    if (try? fm.moveItem(at: item, to: stashTarget)) == nil {
                        try fm.copyItem(at: item, to: stashTarget)
                    }
                }
            }
        }

        // 5. Remove stale `build/` cache (forces clean Rime schema recompilation)
        let buildDir = rimeDir.appendingPathComponent("build")
        if fm.fileExists(atPath: buildDir.path) {
            try? fm.removeItem(at: buildDir)
        }
        if !preserveCustomYAMLs,
           let remaining = try? fm.contentsOfDirectory(at: rimeDir, includingPropertiesForKeys: nil) {
            for item in remaining where item.lastPathComponent.hasSuffix(".custom.yaml") {
                try? fm.removeItem(at: item)
            }
        }

        // 6. Sync new rime-ice files into rimeDir
        let payloadItems = try fm.contentsOfDirectory(at: payloadRoot, includingPropertiesForKeys: nil)
        for src in payloadItems {
            let name = src.lastPathComponent
            if name == ".git" || name == ".github" || name == ".DS_Store" {
                continue
            }
            let dst = rimeDir.appendingPathComponent(name)
            // Do not overwrite user's preserved custom_phrase*.txt if stashed
            if fm.fileExists(atPath: dst.path) {
                try fm.removeItem(at: dst)
            }
            try fm.copyItem(at: src, to: dst)
        }

        // 7. Restore stashed user assets on top
        let preservedItems = (try? fm.contentsOfDirectory(at: preserveDir, includingPropertiesForKeys: nil)) ?? []
        for stashed in preservedItems {
            let dst = rimeDir.appendingPathComponent(stashed.lastPathComponent)
            if fm.fileExists(atPath: dst.path) {
                try fm.removeItem(at: dst)
            }
            if (try? fm.moveItem(at: stashed, to: dst)) == nil {
                try fm.copyItem(at: stashed, to: dst)
            }
        }

        return snapshot
    }

    /// Deploys a local `wanxiang-lts-zh-hans.gram` file into `rimeDir`.
    public static func installWanxiangGram(fromLocalFileURL sourceURL: URL, to rimeDir: URL) throws {
        let fm = FileManager.default
        guard fm.fileExists(atPath: sourceURL.path) else {
            throw InstallerError.invalidGramFile("文件不存在：\(sourceURL.path)")
        }
        let attrs = try fm.attributesOfItem(atPath: sourceURL.path)
        let size = (attrs[.size] as? NSNumber)?.int64Value ?? 0
        guard size > 0 else {
            throw InstallerError.invalidGramFile("文件大小为 0 字节")
        }

        try fm.createDirectory(at: rimeDir, withIntermediateDirectories: true)
        let targetURL = rimeDir.appendingPathComponent(RimeConfigManager.wanxiangGramFileName)
        let tempTarget = rimeDir.appendingPathComponent(".\(RimeConfigManager.wanxiangGramFileName).tmp")

        if fm.fileExists(atPath: tempTarget.path) {
            try? fm.removeItem(at: tempTarget)
        }
        try fm.copyItem(at: sourceURL, to: tempTarget)
        if fm.fileExists(atPath: targetURL.path) {
            _ = try fm.replaceItemAt(targetURL, withItemAt: tempTarget)
        } else {
            try fm.moveItem(at: tempTarget, to: targetURL)
        }
    }

    private static func findRimeIceRoot(in dir: URL) -> URL? {
        let fm = FileManager.default
        let hasRequired: (URL) -> Bool = { candidate in
            guard fm.fileExists(atPath: candidate.appendingPathComponent("default.yaml").path),
                  let items = try? fm.contentsOfDirectory(atPath: candidate.path) else {
                return false
            }
            return items.contains { $0.hasSuffix(".schema.yaml") }
        }

        if hasRequired(dir) {
            return dir
        }

        guard let children = try? fm.contentsOfDirectory(
            at: dir,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        ) else {
            return nil
        }

        for child in children {
            var isDir: ObjCBool = false
            if fm.fileExists(atPath: child.path, isDirectory: &isDir), isDir.boolValue {
                if hasRequired(child) {
                    return child
                }
            }
        }
        return nil
    }
}

// MARK: - Dictionary Version Detection & Remote Update Checker

public struct InstalledDictionaryMetadata: Codable, Equatable, Sendable {
    public let packageID: String
    public let version: String
    public let publishedDate: String?
    public let installedAt: Date

    public init(packageID: String, version: String, publishedDate: String? = nil, installedAt: Date = Date()) {
        self.packageID = packageID
        self.version = version
        self.publishedDate = publishedDate
        self.installedAt = installedAt
    }
}

public enum DictionaryUpdateStatus: Equatable, Sendable {
    case upToDate
    case updateAvailable
    case unknownLocalVersion
}

public struct DictionaryUpdateCheckResult: Equatable, Sendable {
    public let package: DictionaryPackageOption
    public let localVersion: String?
    public let remoteVersion: String
    public let remotePublishedDate: String?
    public let releaseNotesURL: URL?
    public let status: DictionaryUpdateStatus

    public init(
        package: DictionaryPackageOption,
        localVersion: String?,
        remoteVersion: String,
        remotePublishedDate: String? = nil,
        releaseNotesURL: URL? = nil,
        status: DictionaryUpdateStatus
    ) {
        self.package = package
        self.localVersion = localVersion
        self.remoteVersion = remoteVersion
        self.remotePublishedDate = remotePublishedDate
        self.releaseNotesURL = releaseNotesURL
        self.status = status
    }
}

public enum DictionaryUpdateError: LocalizedError, Sendable {
    case unsupportedPackage
    case networkFailed(String)

    public var errorDescription: String? {
        switch self {
        case .unsupportedPackage:
            return "自定义词库暂不支持自动检查版本，可直接导入或更新。"
        case .networkFailed(let msg):
            return "检查远程版本失败：\(msg)"
        }
    }
}

public enum DictionaryVersionService {
    public static let metadataFileName = ".squirrelmate_dict_meta.json"

    public static func loadMetadata(from rimeDir: URL) -> InstalledDictionaryMetadata? {
        let url = rimeDir.appendingPathComponent(metadataFileName)
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(InstalledDictionaryMetadata.self, from: data)
    }

    public static func saveMetadata(_ metadata: InstalledDictionaryMetadata, to rimeDir: URL) throws {
        try FileManager.default.createDirectory(at: rimeDir, withIntermediateDirectories: true)
        let url = rimeDir.appendingPathComponent(metadataFileName)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(metadata)
        try data.write(to: url, options: .atomic)
    }

    /// Detects the installed dictionary version from SquirrelMate metadata, YAML `version:` headers, or schema mtime.
    public static func detectLocalVersion(for package: DictionaryPackageOption, in rimeDir: URL) -> String? {
        if let meta = loadMetadata(from: rimeDir),
           meta.packageID == package.rawValue,
           !meta.version.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return meta.version
        }

        let fm = FileManager.default
        var candidateFiles: [URL] = []
        var fallbackSchemaFile: URL? = nil

        switch package {
        case .rimeIce:
            let schemaURL = rimeDir.appendingPathComponent("rime_ice.schema.yaml")
            fallbackSchemaFile = schemaURL
            candidateFiles.append(rimeDir.appendingPathComponent("rime_ice.dict.yaml"))
            candidateFiles.append(schemaURL)
            let cnDicts = rimeDir.appendingPathComponent("cn_dicts")
            if let items = try? fm.contentsOfDirectory(at: cnDicts, includingPropertiesForKeys: nil) {
                candidateFiles.append(contentsOf: items.filter { $0.lastPathComponent.hasSuffix(".dict.yaml") })
            }
        case .rimeFrost:
            let schemaURL = rimeDir.appendingPathComponent("rime_frost.schema.yaml")
            fallbackSchemaFile = schemaURL
            candidateFiles.append(rimeDir.appendingPathComponent("rime_frost.dict.yaml"))
            candidateFiles.append(schemaURL)
            let cnDictsD = rimeDir.appendingPathComponent("cn_dicts_d")
            if let items = try? fm.contentsOfDirectory(at: cnDictsD, includingPropertiesForKeys: nil) {
                candidateFiles.append(contentsOf: items.filter { $0.lastPathComponent.hasSuffix(".dict.yaml") })
            }
        case .customZip:
            if let items = try? fm.contentsOfDirectory(at: rimeDir, includingPropertiesForKeys: nil) {
                let schemas = items.filter { $0.lastPathComponent.hasSuffix(".schema.yaml") }
                candidateFiles.append(contentsOf: schemas)
                fallbackSchemaFile = schemas.first
            }
        }

        var latestDate: String? = nil
        var fallbackVersionText: String? = nil

        for fileURL in candidateFiles {
            guard let rawVer = readYAMLHeaderVersion(from: fileURL) else { continue }
            if let normalized = extractNormalizedDate(from: rawVer) {
                if latestDate == nil || normalized > latestDate! {
                    latestDate = normalized
                }
            } else if fallbackVersionText == nil {
                fallbackVersionText = rawVer
            }
        }

        if let latestDate {
            return latestDate
        }
        if let fallbackVersionText {
            return fallbackVersionText
        }

        // Last resort: schema file modification date
        if let schemaFile = fallbackSchemaFile,
           fm.fileExists(atPath: schemaFile.path),
           let attrs = try? fm.attributesOfItem(atPath: schemaFile.path),
           let modDate = attrs[.modificationDate] as? Date {
            return formatYYYYMMDD(modDate)
        }

        return nil
    }

    /// Reads the `version:` value from only the first 4 KB of a YAML/dict file so huge `.dict.yaml` files stay instant.
    public static func readYAMLHeaderVersion(from fileURL: URL) -> String? {
        guard let handle = try? FileHandle(forReadingFrom: fileURL) else { return nil }
        defer { try? handle.close() }
        guard let data = try? handle.read(upToCount: 4096),
              let head = String(data: data, encoding: .utf8) else {
            return nil
        }

        for rawLine in head.components(separatedBy: .newlines) {
            let trimmed = rawLine.trimmingCharacters(in: .whitespaces)
            if trimmed == "..." { break }
            if trimmed.isEmpty || trimmed.hasPrefix("#") { continue }
            guard trimmed.hasPrefix("version:") else { continue }
            var val = String(trimmed.dropFirst("version:".count))
            if let commentRange = val.range(of: " #") {
                val = String(val[..<commentRange.lowerBound])
            }
            val = val.trimmingCharacters(in: .whitespacesAndNewlines)
            if (val.hasPrefix("\"") && val.hasSuffix("\"")) || (val.hasPrefix("'") && val.hasSuffix("'")),
               val.count >= 2 {
                val = String(val.dropFirst().dropLast())
            }
            if !val.isEmpty {
                return val
            }
        }
        return nil
    }

    /// Normalizes common date-like version strings (`2026.01.06`, `2026-1-6`, `20260106`, ISO8601) to `YYYY-MM-DD`.
    public static func extractNormalizedDate(from raw: String) -> String? {
        let ns = raw as NSString
        let range = NSRange(location: 0, length: ns.length)

        if let regex = try? NSRegularExpression(pattern: #"(20\d{2})[-./](\d{1,2})[-./](\d{1,2})"#),
           let match = regex.firstMatch(in: raw, range: range),
           let y = Int(ns.substring(with: match.range(at: 1))),
           let m = Int(ns.substring(with: match.range(at: 2))),
           let d = Int(ns.substring(with: match.range(at: 3))),
           (1...12).contains(m), (1...31).contains(d) {
            return String(format: "%04d-%02d-%02d", y, m, d)
        }

        if let regex = try? NSRegularExpression(pattern: #"(?:^|[^0-9])(20\d{2})(\d{2})(\d{2})(?:[^0-9]|$)"#),
           let match = regex.firstMatch(in: raw, range: range),
           let y = Int(ns.substring(with: match.range(at: 1))),
           let m = Int(ns.substring(with: match.range(at: 2))),
           let d = Int(ns.substring(with: match.range(at: 3))),
           (1...12).contains(m), (1...31).contains(d) {
            return String(format: "%04d-%02d-%02d", y, m, d)
        }

        return nil
    }

    public static func compareVersions(
        local: String?,
        remote: String,
        remotePublishedDate: String? = nil
    ) -> DictionaryUpdateStatus {
        guard let localTrimmed = local?.trimmingCharacters(in: .whitespacesAndNewlines),
              !localTrimmed.isEmpty else {
            return .unknownLocalVersion
        }
        let remoteTrimmed = remote.trimmingCharacters(in: .whitespacesAndNewlines)

        let normLocal = localTrimmed.lowercased().replacingOccurrences(of: ".", with: "-")
        let normRemote = remoteTrimmed.lowercased().replacingOccurrences(of: ".", with: "-")
        if normLocal == normRemote {
            return .upToDate
        }

        let localDate = extractNormalizedDate(from: localTrimmed)
        let remoteDate = extractNormalizedDate(from: remoteTrimmed)
            ?? remotePublishedDate.flatMap { extractNormalizedDate(from: $0) }

        if let l = localDate, let r = remoteDate {
            return l >= r ? .upToDate : .updateAvailable
        }

        return .unknownLocalVersion
    }

    /// Queries the latest remote version for `rime-ice` or `rime-frost` without downloading the archive.
    public static func checkForUpdates(
        package: DictionaryPackageOption,
        source: RimeIceDownloadSource,
        rimeDir: URL
    ) async throws -> DictionaryUpdateCheckResult {
        guard package != .customZip else {
            throw DictionaryUpdateError.unsupportedPackage
        }

        let localVersion = detectLocalVersion(for: package, in: rimeDir)

        switch package {
        case .rimeIce:
            let remote = try await fetchLatestRimeIceRelease(source: source)
            let status = compareVersions(
                local: localVersion,
                remote: remote.version,
                remotePublishedDate: remote.publishedDate
            )
            return DictionaryUpdateCheckResult(
                package: package,
                localVersion: localVersion,
                remoteVersion: remote.version,
                remotePublishedDate: remote.publishedDate,
                releaseNotesURL: remote.url,
                status: status
            )
        case .rimeFrost:
            let remote = try await fetchLatestRimeFrostCommit()
            let status = compareVersions(
                local: localVersion,
                remote: remote.version,
                remotePublishedDate: remote.publishedDate
            )
            return DictionaryUpdateCheckResult(
                package: package,
                localVersion: localVersion,
                remoteVersion: remote.version,
                remotePublishedDate: remote.publishedDate,
                releaseNotesURL: remote.url,
                status: status
            )
        case .customZip:
            throw DictionaryUpdateError.unsupportedPackage
        }
    }

    private struct RemoteVersionInfo {
        let version: String
        let publishedDate: String?
        let url: URL?
    }

    private static func makeSession() -> URLSession {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 10
        config.timeoutIntervalForResource = 15
        return URLSession(configuration: config)
    }

    private static func fetchLatestRimeIceRelease(source: RimeIceDownloadSource) async throws -> RemoteVersionInfo {
        let session = makeSession()
        defer { session.invalidateAndCancel() }

        // 1. Primary: GitHub Releases API (exact release tag + published_at)
        if let apiURL = URL(string: "https://api.github.com/repos/iDvel/rime-ice/releases/latest") {
            var req = URLRequest(url: apiURL)
            req.setValue("SquirrelMate/1.0 (macOS)", forHTTPHeaderField: "User-Agent")
            req.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
            if let (data, resp) = try? await session.data(for: req),
               let http = resp as? HTTPURLResponse,
               (200..<300).contains(http.statusCode),
               let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let tag = json["tag_name"] as? String, !tag.isEmpty {
                let published = (json["published_at"] as? String).flatMap { extractNormalizedDate(from: $0) }
                let htmlURL = (json["html_url"] as? String).flatMap { URL(string: $0) }
                let displayVersion = (extractNormalizedDate(from: tag) == nil && published != nil) ? published! : tag
                return RemoteVersionInfo(version: displayVersion, publishedDate: published, url: htmlURL)
            }
        }

        // 2. Fallback: HEAD request to NJU mirror or GitHub redirect
        let fallbackURLString = (source == .njuMirror)
            ? "https://mirror.nju.edu.cn/github-release/iDvel/rime-ice/LatestRelease/full.zip"
            : "https://github.com/iDvel/rime-ice/releases/latest"
        guard let fallbackURL = URL(string: fallbackURLString) else {
            throw DictionaryUpdateError.networkFailed("无法构造检查更新地址")
        }
        var headReq = URLRequest(url: fallbackURL)
        headReq.httpMethod = "HEAD"
        headReq.setValue("SquirrelMate/1.0 (macOS)", forHTTPHeaderField: "User-Agent")

        let (_, resp): (Data, URLResponse)
        do {
            (_, resp) = try await session.data(for: headReq)
        } catch {
            throw DictionaryUpdateError.networkFailed(error.localizedDescription)
        }

        if let http = resp as? HTTPURLResponse {
            if let finalURL = http.url, finalURL.path.contains("/releases/tag/") {
                let tag = finalURL.lastPathComponent
                if !tag.isEmpty && tag != "latest" {
                    return RemoteVersionInfo(version: tag, publishedDate: extractNormalizedDate(from: tag), url: finalURL)
                }
            }
            if let lastMod = http.value(forHTTPHeaderField: "Last-Modified"),
               let date = parseHTTPDate(lastMod) {
                let formatted = formatYYYYMMDD(date)
                return RemoteVersionInfo(
                    version: formatted,
                    publishedDate: formatted,
                    url: URL(string: "https://github.com/iDvel/rime-ice/releases/latest")
                )
            }
            if !(200..<400).contains(http.statusCode) {
                throw DictionaryUpdateError.networkFailed("HTTP \(http.statusCode)")
            }
        }

        throw DictionaryUpdateError.networkFailed("未能解析远程版本信息")
    }

    private static func fetchLatestRimeFrostCommit() async throws -> RemoteVersionInfo {
        let session = makeSession()
        defer { session.invalidateAndCancel() }

        guard let apiURL = URL(string: "https://api.github.com/repos/gaboolic/rime-frost/commits/master") else {
            throw DictionaryUpdateError.networkFailed("无效的检查地址")
        }
        var req = URLRequest(url: apiURL)
        req.setValue("SquirrelMate/1.0 (macOS)", forHTTPHeaderField: "User-Agent")
        req.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")

        let (data, resp): (Data, URLResponse)
        do {
            (data, resp) = try await session.data(for: req)
        } catch {
            throw DictionaryUpdateError.networkFailed(error.localizedDescription)
        }

        guard let http = resp as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
            throw DictionaryUpdateError.networkFailed("HTTP \(code)")
        }

        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let sha = json["sha"] as? String, !sha.isEmpty else {
            throw DictionaryUpdateError.networkFailed("未能解析白霜拼音提交记录")
        }

        let shortSHA = String(sha.prefix(7))
        let commit = json["commit"] as? [String: Any]
        let committer = commit?["committer"] as? [String: Any]
        let dateStr = (committer?["date"] as? String).flatMap { extractNormalizedDate(from: $0) }
        let htmlURL = (json["html_url"] as? String).flatMap { URL(string: $0) }
        let versionLabel = dateStr.map { "\($0) (\(shortSHA))" } ?? shortSHA
        return RemoteVersionInfo(version: versionLabel, publishedDate: dateStr, url: htmlURL)
    }

    private static func parseHTTPDate(_ raw: String) -> Date? {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "EEE, dd MMM yyyy HH:mm:ss zzz"
        return formatter.date(from: raw)
    }

    private static func formatYYYYMMDD(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }
}
