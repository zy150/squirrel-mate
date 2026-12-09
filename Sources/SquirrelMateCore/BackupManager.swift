import Foundation

public enum BackupKind: String, Codable, Sendable {
    case configPatch = "config_patch"
    case manual = "manual"
    case fullBeforeInstall = "full_before_install"
    case beforeRestore = "before_restore"

    public var displayTitle: String {
        switch self {
        case .configPatch: return "保存前自动快照"
        case .manual: return "手动全量备份"
        case .fullBeforeInstall: return "安装词库前全量备份"
        case .beforeRestore: return "恢复前防悔快照"
        }
    }

    public var isLightweight: Bool {
        self == .configPatch
    }
}

public struct BackupSnapshotMetadata: Codable, Identifiable, Equatable, Sendable {
    public let id: String
    public let createdAt: Date
    public let kind: BackupKind
    public let note: String
    public let sourcePath: String
    public let fileCount: Int
    public let totalBytes: Int64
    public let sampleFiles: [String]
    public let skippedLargeGramFiles: [String]

    public init(
        id: String,
        createdAt: Date,
        kind: BackupKind,
        note: String,
        sourcePath: String,
        fileCount: Int,
        totalBytes: Int64,
        sampleFiles: [String],
        skippedLargeGramFiles: [String] = []
    ) {
        self.id = id
        self.createdAt = createdAt
        self.kind = kind
        self.note = note
        self.sourcePath = sourcePath
        self.fileCount = fileCount
        self.totalBytes = totalBytes
        self.sampleFiles = sampleFiles
        self.skippedLargeGramFiles = skippedLargeGramFiles
    }

    public var formattedSize: String {
        if totalBytes < 1024 {
            return "\(totalBytes) B"
        } else if totalBytes < 1024 * 1024 {
            return String(format: "%.1f KB", Double(totalBytes) / 1024.0)
        } else {
            return String(format: "%.1f MB", Double(totalBytes) / (1024.0 * 1024.0))
        }
    }
}

public struct BackupSnapshot: Identifiable, Equatable, Sendable {
    public var id: String { metadata.id }
    public let directoryURL: URL
    public let metadata: BackupSnapshotMetadata

    public var filesDirectoryURL: URL {
        directoryURL.appendingPathComponent("files")
    }
}

public final class BackupManager: Sendable {
    public let backupsRoot: URL
    public let maxRollingConfigPatches: Int

    public static var defaultBackupsRoot: URL {
        if let envOverride = ProcessInfo.processInfo.environment["SQUIRREL_MATE_BACKUP_DIR"],
           !envOverride.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return URL(fileURLWithPath: (envOverride as NSString).expandingTildeInPath).standardizedFileURL
        }
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support")
        return appSupport.appendingPathComponent("SquirrelMate/Backups").standardizedFileURL
    }

    public init(backupsRoot: URL = BackupManager.defaultBackupsRoot, maxRollingConfigPatches: Int = 30) {
        self.backupsRoot = backupsRoot
        self.maxRollingConfigPatches = maxRollingConfigPatches
    }

    public func listSnapshots() -> [BackupSnapshot] {
        let fm = FileManager.default
        guard fm.fileExists(atPath: backupsRoot.path),
              let dirs = try? fm.contentsOfDirectory(
                  at: backupsRoot,
                  includingPropertiesForKeys: [.isDirectoryKey],
                  options: [.skipsHiddenFiles]
              ) else {
            return []
        }

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601

        var snapshots: [BackupSnapshot] = []
        for dir in dirs {
            let metaURL = dir.appendingPathComponent("metadata.json")
            guard fm.fileExists(atPath: metaURL.path),
                  let data = try? Data(contentsOf: metaURL),
                  let meta = try? decoder.decode(BackupSnapshotMetadata.self, from: data) else {
                continue
            }
            snapshots.append(BackupSnapshot(directoryURL: dir, metadata: meta))
        }

        return snapshots.sorted { $0.metadata.createdAt > $1.metadata.createdAt }
    }

    @discardableResult
    public func createSnapshot(
        from rimeDir: URL,
        kind: BackupKind,
        note: String = ""
    ) throws -> BackupSnapshot {
        let fm = FileManager.default
        try fm.createDirectory(at: backupsRoot, withIntermediateDirectories: true)

        let now = Date()
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyyMMdd-HHmmss-SSS"
        let baseID = "\(formatter.string(from: now))_\(kind.rawValue)"

        var snapshotID = baseID
        var counter = 1
        while fm.fileExists(atPath: backupsRoot.appendingPathComponent(snapshotID).path) {
            snapshotID = "\(baseID)_\(counter)"
            counter += 1
        }

        let snapshotDir = backupsRoot.appendingPathComponent(snapshotID)
        let filesDir = snapshotDir.appendingPathComponent("files")
        try fm.createDirectory(at: filesDir, withIntermediateDirectories: true)

        var fileCount = 0
        var totalBytes: Int64 = 0
        var sampleFiles: [String] = []
        var skippedGrams: [String] = []

        if fm.fileExists(atPath: rimeDir.path),
           let items = try? fm.contentsOfDirectory(at: rimeDir, includingPropertiesForKeys: [.isDirectoryKey, .fileSizeKey], options: []) {
            for item in items.sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) {
                let name = item.lastPathComponent
                if name == ".DS_Store" || name == "build" {
                    continue
                }

                if kind.isLightweight {
                    // Lightweight snapshot: only top-level *.yaml and custom_phrase*.txt
                    let isYAML = name.hasSuffix(".yaml")
                    let isPhrase = name.hasPrefix("custom_phrase") && name.hasSuffix(".txt")
                    guard isYAML || isPhrase else { continue }

                    let dest = filesDir.appendingPathComponent(name)
                    try fm.copyItem(at: item, to: dest)
                    let bytes = directoryOrFileSize(at: dest)
                    fileCount += 1
                    totalBytes += bytes
                    if sampleFiles.count < 8 { sampleFiles.append(name) }
                } else {
                    // Full snapshot: copy everything except build/; hardlink or skip huge .gram files
                    let dest = filesDir.appendingPathComponent(name)
                    if name.hasSuffix(".gram") {
                        let itemBytes = directoryOrFileSize(at: item)
                        // Try fast APFS hardlink first; if cross-volume or unsupported, record in skippedGrams if > 10MB
                        if (try? fm.linkItem(at: item, to: dest)) != nil {
                            fileCount += 1
                            totalBytes += itemBytes
                            if sampleFiles.count < 8 { sampleFiles.append(name) }
                        } else if itemBytes > 10 * 1024 * 1024 {
                            skippedGrams.append(name)
                        } else {
                            try fm.copyItem(at: item, to: dest)
                            fileCount += 1
                            totalBytes += itemBytes
                            if sampleFiles.count < 8 { sampleFiles.append(name) }
                        }
                    } else {
                        try fm.copyItem(at: item, to: dest)
                        let bytes = directoryOrFileSize(at: dest)
                        fileCount += 1
                        totalBytes += bytes
                        if sampleFiles.count < 8 { sampleFiles.append(name) }
                    }
                }
            }
        }

        let meta = BackupSnapshotMetadata(
            id: snapshotID,
            createdAt: now,
            kind: kind,
            note: note.isEmpty ? kind.displayTitle : note,
            sourcePath: rimeDir.path,
            fileCount: fileCount,
            totalBytes: totalBytes,
            sampleFiles: sampleFiles,
            skippedLargeGramFiles: skippedGrams
        )

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        let metaData = try encoder.encode(meta)
        try metaData.write(to: snapshotDir.appendingPathComponent("metadata.json"), options: .atomic)

        if kind == .configPatch {
            pruneOldConfigPatchSnapshots()
        }

        return BackupSnapshot(directoryURL: snapshotDir, metadata: meta)
    }

    public func restoreSnapshot(
        _ snapshot: BackupSnapshot,
        to rimeDir: URL,
        createSafetySnapshot: Bool = true
    ) throws {
        let fm = FileManager.default
        if createSafetySnapshot && fm.fileExists(atPath: rimeDir.path) {
            _ = try createSnapshot(
                from: rimeDir,
                kind: .beforeRestore,
                note: "恢复快照 \(snapshot.id) 前自动保护备份"
            )
        }

        try fm.createDirectory(at: rimeDir, withIntermediateDirectories: true)
        let filesDir = snapshot.filesDirectoryURL

        if snapshot.metadata.kind.isLightweight {
            // Restore backed up *.yaml & custom_phrase*.txt, and remove any *.custom.yaml that didn't exist in snapshot
            let backedUpItems = (try? fm.contentsOfDirectory(at: filesDir, includingPropertiesForKeys: nil)) ?? []
            let backedUpNames = Set(backedUpItems.map(\.lastPathComponent))

            if let existing = try? fm.contentsOfDirectory(at: rimeDir, includingPropertiesForKeys: nil) {
                for url in existing {
                    let name = url.lastPathComponent
                    if name.hasSuffix(".custom.yaml") && !backedUpNames.contains(name) {
                        try? fm.removeItem(at: url)
                    }
                }
            }

            for src in backedUpItems {
                let dst = rimeDir.appendingPathComponent(src.lastPathComponent)
                if fm.fileExists(atPath: dst.path) {
                    try fm.removeItem(at: dst)
                }
                try fm.copyItem(at: src, to: dst)
            }
        } else {
            // Full snapshot restore: keep skipped large .gram files intact in rimeDir, replace everything else
            let backedUpItems = (try? fm.contentsOfDirectory(at: filesDir, includingPropertiesForKeys: nil)) ?? []
            let backedUpNames = Set(backedUpItems.map(\.lastPathComponent))
            let preservedGrams = Set(snapshot.metadata.skippedLargeGramFiles)

            if let existing = try? fm.contentsOfDirectory(at: rimeDir, includingPropertiesForKeys: nil) {
                for url in existing {
                    let name = url.lastPathComponent
                    if preservedGrams.contains(name) || (name.hasSuffix(".gram") && !backedUpNames.contains(name)) {
                        continue
                    }
                    try fm.removeItem(at: url)
                }
            }

            for src in backedUpItems {
                let dst = rimeDir.appendingPathComponent(src.lastPathComponent)
                if fm.fileExists(atPath: dst.path) {
                    try fm.removeItem(at: dst)
                }
                try fm.copyItem(at: src, to: dst)
            }
        }
    }

    public func deleteSnapshot(_ snapshot: BackupSnapshot) throws {
        let fm = FileManager.default
        if fm.fileExists(atPath: snapshot.directoryURL.path) {
            try fm.removeItem(at: snapshot.directoryURL)
        }
    }

    private func pruneOldConfigPatchSnapshots() {
        let configSnapshots = listSnapshots().filter { $0.metadata.kind == .configPatch }
        guard configSnapshots.count > maxRollingConfigPatches else { return }
        for old in configSnapshots.dropFirst(maxRollingConfigPatches) {
            try? deleteSnapshot(old)
        }
    }

    private func directoryOrFileSize(at url: URL) -> Int64 {
        let fm = FileManager.default
        var isDir: ObjCBool = false
        guard fm.fileExists(atPath: url.path, isDirectory: &isDir) else { return 0 }
        if !isDir.boolValue {
            let attrs = try? fm.attributesOfItem(atPath: url.path)
            return (attrs?[.size] as? NSNumber)?.int64Value ?? 0
        }
        var sum: Int64 = 0
        if let enumerator = fm.enumerator(at: url, includingPropertiesForKeys: [.fileSizeKey, .isRegularFileKey]) {
            for case let fileURL as URL in enumerator {
                if let vals = try? fileURL.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey]),
                   vals.isRegularFile == true,
                   let sz = vals.fileSize {
                    sum += Int64(sz)
                }
            }
        }
        return sum
    }
}
