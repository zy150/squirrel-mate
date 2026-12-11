import Foundation

// MARK: - Curated Dictionary Package Options

public enum DictionaryPackageOption: String, CaseIterable, Identifiable, Sendable {
    case rimeIce = "rime_ice"
    case rimeFrost = "rime_frost"
    case customZip = "custom_zip"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .rimeIce: return "雾凇拼音（推荐）"
        case .rimeFrost: return "白霜拼音"
        case .customZip: return "自定义词库"
        }
    }

    public var shortName: String {
        switch self {
        case .rimeIce: return "雾凇拼音"
        case .rimeFrost: return "白霜拼音"
        case .customZip: return "自定义词库"
        }
    }

    public var subtitle: String {
        switch self {
        case .rimeIce:
            return "社区最主流的现代汉语词库，维护最活跃，覆盖日常/网络/专业词条。"
        case .rimeFrost:
            return "基于雾凇精简调优，减少生僻词干扰，适合喜欢清爽候选词的用户。"
        case .customZip:
            return "填入任意兼容 Rime 词库的 GitHub Release ZIP 直链，或从本地导入。"
        }
    }

    public func downloadURL(for source: RimeIceDownloadSource, customURL: String) -> String {
        switch self {
        case .rimeIce:
            switch source {
            case .njuMirror:
                return "https://mirror.nju.edu.cn/github-release/iDvel/rime-ice/LatestRelease/full.zip"
            case .githubOfficial:
                return "https://github.com/iDvel/rime-ice/releases/latest/download/full.zip"
            case .customMirror:
                return customURL.trimmingCharacters(in: .whitespacesAndNewlines)
            }
        case .rimeFrost:
            switch source {
            case .njuMirror:
                return "https://ghfast.top/https://github.com/gaboolic/rime-frost/archive/refs/heads/master.zip"
            case .githubOfficial:
                return "https://github.com/gaboolic/rime-frost/archive/refs/heads/master.zip"
            case .customMirror:
                return customURL.trimmingCharacters(in: .whitespacesAndNewlines)
            }
        case .customZip:
            return customURL.trimmingCharacters(in: .whitespacesAndNewlines)
        }
    }
}

// MARK: - Wanxiang Grammar Model Uninstall

public extension RimeInstallerService {
    /// Deletes `wanxiang-lts-zh-hans.gram` from the target Rime directory to reclaim disk space (~364 MB).
    static func uninstallWanxiangGram(in rimeDir: URL) throws -> Bool {
        let gramURL = rimeDir.appendingPathComponent("wanxiang-lts-zh-hans.gram")
        let fm = FileManager.default
        guard fm.fileExists(atPath: gramURL.path) else {
            return false
        }
        try fm.removeItem(at: gramURL)
        return true
    }

    /// Safely uninstalls installed Rime dictionary/schema files while preserving userdb, installation.yaml, user.yaml, .gram, and .custom.yaml.
    @discardableResult
    static func uninstallDictionary(in rimeDir: URL, backupManager: BackupManager) throws -> BackupSnapshot? {
        let fm = FileManager.default
        guard fm.fileExists(atPath: rimeDir.path) else { return nil }

        let snapshot = try backupManager.createSnapshot(
            from: rimeDir,
            kind: .manual,
            note: "卸载词库前自动安全备份"
        )

        let items = try fm.contentsOfDirectory(at: rimeDir, includingPropertiesForKeys: nil)
        for item in items {
            let name = item.lastPathComponent
            let shouldKeep =
                name == "installation.yaml"
                || name == "user.yaml"
                || name.hasSuffix(".userdb")
                || name.hasSuffix(".gram")
                || name.hasSuffix(".custom.yaml")
                || name == "sync"
                || name == ".DS_Store"
            if !shouldKeep {
                try? fm.removeItem(at: item)
            }
        }
        return snapshot
    }
}

// MARK: - Saved User Preference Profiles (Presets)

public struct SavedAppOption: Codable, Equatable, Sendable {
    public var bundleID: String
    public var asciiMode: Bool
    public var noInline: Bool

    public init(from opt: PerAppOption) {
        self.bundleID = opt.bundleID
        self.asciiMode = opt.asciiMode
        self.noInline = opt.noInline
    }

    public func toPerAppOption() -> PerAppOption {
        PerAppOption(bundleID: bundleID, asciiMode: asciiMode, noInline: noInline)
    }
}

public struct ConfigProfile: Codable, Identifiable, Equatable, Sendable {
    public let id: String
    public var name: String
    public let createdAt: Date

    public var primarySchemaID: String
    public var syncDoublePinyinAuxSchemas: Bool
    public var enableWanxiangGrammar: Bool
    public var lightSchemeID: String
    public var darkSchemeID: String
    public var fontFace: String
    public var fontPoint: Double
    public var labelFontPoint: Double
    public var commentFontPoint: Double
    public var candidateLayoutRaw: String
    public var inlinePreedit: Bool
    public var cornerRadius: Double
    public var hilitedCornerRadius: Double
    public var translucency: Bool
    public var pageSize: Int
    public var memorizeSize: Bool
    public var leftShiftRaw: String
    public var enableCommaPeriodPaging: Bool
    public var enabledFuzzyGroups: [FuzzyPinyinGroup]
    public var enabledExtendedTypoGroups: [ExtendedTypoGroup]
    public var appOptions: [SavedAppOption]

    public init(name: String, from state: RimeConfigState, id: String = UUID().uuidString, createdAt: Date = Date()) {
        self.id = id
        self.name = name
        self.createdAt = createdAt
        self.primarySchemaID = state.primarySchemaID
        self.syncDoublePinyinAuxSchemas = state.syncDoublePinyinAuxSchemas
        self.enableWanxiangGrammar = state.enableWanxiangGrammar
        self.lightSchemeID = state.lightSchemeID
        self.darkSchemeID = state.darkSchemeID
        self.fontFace = state.fontFace
        self.fontPoint = state.fontPoint
        self.labelFontPoint = state.labelFontPoint
        self.commentFontPoint = state.commentFontPoint
        self.candidateLayoutRaw = state.candidateLayout.rawValue
        self.inlinePreedit = state.inlinePreedit
        self.cornerRadius = state.cornerRadius
        self.hilitedCornerRadius = state.hilitedCornerRadius
        self.translucency = state.translucency
        self.pageSize = state.pageSize
        self.memorizeSize = state.memorizeSize
        self.leftShiftRaw = state.leftShiftBehavior.rawValue
        self.enableCommaPeriodPaging = state.enableCommaPeriodPaging
        self.enabledFuzzyGroups = Array(state.enabledFuzzyGroups)
        self.enabledExtendedTypoGroups = Array(state.enabledExtendedTypoGroups)
        self.appOptions = state.appOptions.values.map { SavedAppOption(from: $0) }
    }

    public func apply(to state: inout RimeConfigState) {
        state.primarySchemaID = primarySchemaID
        state.syncDoublePinyinAuxSchemas = syncDoublePinyinAuxSchemas
        state.enableWanxiangGrammar = enableWanxiangGrammar
        state.lightSchemeID = lightSchemeID
        state.darkSchemeID = darkSchemeID
        state.fontFace = fontFace
        state.fontPoint = fontPoint
        state.labelFontPoint = labelFontPoint
        state.commentFontPoint = commentFontPoint
        state.candidateLayout = CandidateListLayout(rawValue: candidateLayoutRaw) ?? .linear
        state.inlinePreedit = inlinePreedit
        state.cornerRadius = cornerRadius
        state.hilitedCornerRadius = hilitedCornerRadius
        state.translucency = translucency
        state.pageSize = min(max(pageSize, 4), 9)
        state.memorizeSize = memorizeSize
        state.leftShiftBehavior = ShiftSwitchBehavior(rawValue: leftShiftRaw) ?? .commitCode
        state.enableCommaPeriodPaging = enableCommaPeriodPaging
        state.enabledFuzzyGroups = Set(enabledFuzzyGroups)
        state.enabledExtendedTypoGroups = Set(enabledExtendedTypoGroups)
        var map: [String: PerAppOption] = [:]
        for item in appOptions {
            map[item.bundleID] = item.toPerAppOption()
        }
        state.appOptions = map
    }

    public var summaryText: String {
        let schema = RimeSchemaCatalog.descriptor(for: primarySchemaID).name
        let skin = ThemePresets.allBuiltInSchemes[lightSchemeID]?.name ?? lightSchemeID
        return "\(schema) · \(skin) · \(pageSize) 词"
    }
}

public final class ProfileStore: @unchecked Sendable {
    public let fileURL: URL

    public init(fileURL: URL? = nil) {
        if let custom = fileURL {
            self.fileURL = custom
        } else {
            let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? FileManager.default.temporaryDirectory
            self.fileURL = appSupport.appendingPathComponent("SquirrelMate/profiles.json")
        }
    }

    public func loadProfiles() -> [ConfigProfile] {
        guard let data = try? Data(contentsOf: fileURL),
              let decoded = try? JSONDecoder().decode([ConfigProfile].self, from: data) else {
            return []
        }
        return decoded.sorted { $0.createdAt > $1.createdAt }
    }

    public func saveProfiles(_ profiles: [ConfigProfile]) throws {
        try FileManager.default.createDirectory(at: fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(profiles)
        try data.write(to: fileURL, options: .atomic)
    }
}

// MARK: - User Custom Phrase Dictionary (custom_phrase.txt)

public struct CustomPhraseEntry: Identifiable, Equatable, Sendable {
    public let id: String
    public var text: String
    public var code: String
    public var weight: Int

    public init(text: String, code: String, weight: Int = 100, id: String = UUID().uuidString) {
        self.id = id
        self.text = text
        self.code = code
        self.weight = weight
    }
}

public enum CustomPhraseStore {
    public static func load(from rimeDir: URL) -> [CustomPhraseEntry] {
        let fileURL = rimeDir.appendingPathComponent("custom_phrase.txt")
        guard let content = try? String(contentsOf: fileURL, encoding: .utf8) else { return [] }
        var entries: [CustomPhraseEntry] = []
        for rawLine in content.components(separatedBy: .newlines) {
            let trimmed = rawLine.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty || trimmed.hasPrefix("#") { continue }
            let cols = rawLine.components(separatedBy: "\t")
            guard cols.count >= 2 else { continue }
            let text = cols[0].trimmingCharacters(in: .whitespaces)
            let code = cols[1].trimmingCharacters(in: .whitespaces)
            let weight = cols.count >= 3 ? (Int(cols[2].trimmingCharacters(in: .whitespaces)) ?? 100) : 100
            if !text.isEmpty && !code.isEmpty {
                entries.append(CustomPhraseEntry(text: text, code: code, weight: weight))
            }
        }
        return entries
    }

    public static func save(_ entries: [CustomPhraseEntry], to rimeDir: URL) throws {
        let fileURL = rimeDir.appendingPathComponent("custom_phrase.txt")
        try FileManager.default.createDirectory(at: rimeDir, withIntermediateDirectories: true)

        // Preserve any existing header comments
        var headerLines: [String] = []
        if let existing = try? String(contentsOf: fileURL, encoding: .utf8) {
            for line in existing.components(separatedBy: .newlines) {
                let trimmed = line.trimmingCharacters(in: .whitespaces)
                if trimmed.hasPrefix("#") || trimmed.isEmpty {
                    headerLines.append(line)
                } else {
                    break
                }
            }
        }
        if headerLines.isEmpty {
            headerLines = [
                "# Rime table (Managed by SquirrelMate)",
                "# 格式：词条<Tab>拼音编码<Tab>权重（越大越靠前）",
                ""
            ]
        }

        let bodyLines = entries.map { "\($0.text)\t\($0.code)\t\($0.weight)" }
        let output = (headerLines + bodyLines).joined(separator: "\n") + "\n"
        try output.write(to: fileURL, atomically: true, encoding: .utf8)
    }
}

// MARK: - Community Skin YAML Share & Import Codec

public enum ThemeImportError: LocalizedError, Equatable, Sendable {
    case emptyInput
    case invalidYAMLStructure

    public var errorDescription: String? {
        switch self {
        case .emptyInput:
            return "请先粘贴皮肤 YAML 配置代码。"
        case .invalidYAMLStructure:
            return "未能识别到有效的鼠须管皮肤配色字段（如 back_color、hilited_candidate_back_color 等）。请确认粘贴的是 Rime preset_color_schemes 格式。"
        }
    }
}

public enum ThemeYAMLCodec {
    /// Exports a scheme + current typography/layout as clean community-shareable YAML.
    public static func exportYAML(
        scheme: RimeColorScheme,
        fontFace: String,
        fontPoint: Double,
        labelFontPoint: Double,
        commentFontPoint: Double,
        cornerRadius: Double,
        hilitedCornerRadius: Double,
        layout: CandidateListLayout,
        inlinePreedit: Bool
    ) -> String {
        var map = YAMLMap()
        map["name"] = .string(scheme.name)
        map["author"] = .string(scheme.author)
        if !fontFace.isEmpty {
            map["font_face"] = .string(fontFace)
        }
        map["font_point"] = .int(Int(fontPoint.rounded()))
        map["label_font_point"] = .int(Int(labelFontPoint.rounded()))
        map["comment_font_point"] = .int(Int(commentFontPoint.rounded()))
        map["candidate_list_layout"] = .string(layout.rawValue)
        map["text_orientation"] = .string("horizontal")
        map["inline_preedit"] = .bool(inlinePreedit)
        map["corner_radius"] = .int(Int(cornerRadius.rounded()))
        map["hilited_corner_radius"] = .int(Int(hilitedCornerRadius.rounded()))
        map["color_space"] = .string(scheme.colorSpace.rawValue)
        map["back_color"] = .hex(scheme.backColor.rimeHexString)
        if let bc = scheme.borderColor {
            map["border_color"] = .hex(bc.rimeHexString)
        }
        map["candidate_text_color"] = .hex(scheme.candidateTextColor.rimeHexString)
        map["comment_text_color"] = .hex(scheme.commentTextColor.rimeHexString)
        map["label_color"] = .hex(scheme.labelColor.rimeHexString)
        map["hilited_candidate_back_color"] = .hex(scheme.hilitedCandidateBackColor.rimeHexString)
        map["hilited_candidate_text_color"] = .hex(scheme.hilitedCandidateTextColor.rimeHexString)
        map["hilited_comment_text_color"] = .hex(scheme.hilitedCommentTextColor.rimeHexString)
        map["hilited_candidate_label_color"] = .hex(scheme.hilitedCandidateLabelColor.rimeHexString)
        map["text_color"] = .hex(scheme.textColor.rimeHexString)
        map["hilited_text_color"] = .hex(scheme.hilitedTextColor.rimeHexString)

        var outer = YAMLMap()
        outer[scheme.id] = .map(map)
        var root = YAMLMap()
        root["preset_color_schemes"] = .map(outer)
        let header = "# SquirrelMate 分享皮肤：\(scheme.name)\n# 可直接粘贴回 SquirrelMate「外观皮肤 → 粘贴导入社区皮肤 YAML」使用\n"
        return header + RimeYAML.emit(.map(root))
    }

    /// Parses pasted community skin YAML (supports full patch, preset_color_schemes, named block, or raw fields).
    public static func importScheme(from rawText: String, fallbackID: String = "imported_skin") throws -> RimeColorScheme {
        let trimmed = rawText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw ThemeImportError.emptyInput }

        let parsed = RimeYAML.parse(trimmed)
        guard case .map(let rootMap, flow: _) = parsed else {
            throw ThemeImportError.invalidYAMLStructure
        }

        // Unwrap common outer wrappers: patch -> preset_color_schemes -> <id> -> fields
        var schemeID = fallbackID
        var fieldsMap: YAMLMap? = nil

        let colorFieldKeys: Set<String> = [
            "back_color", "border_color", "candidate_text_color",
            "hilited_candidate_back_color", "hilited_candidate_text_color", "text_color"
        ]

        func looksLikeSchemeFields(_ m: YAMLMap) -> Bool {
            m.keys.contains { colorFieldKeys.contains($0) }
        }

        if looksLikeSchemeFields(rootMap) {
            fieldsMap = rootMap
        } else {
            var cursor = rootMap
            if case .map(let p, flow: _) = cursor["patch"] {
                cursor = p
            }
            if case .map(let pcs, flow: _) = cursor["preset_color_schemes"] {
                cursor = pcs
            }
            // Check slash-key style e.g. `preset_color_schemes/my_skin:`
            for entry in cursor.entries {
                let k = entry.key
                if case .map(let child, flow: _) = entry.value, looksLikeSchemeFields(child) {
                    if k.hasPrefix("preset_color_schemes/") {
                        schemeID = String(k.dropFirst("preset_color_schemes/".count))
                    } else {
                        schemeID = k
                    }
                    fieldsMap = child
                    break
                }
            }
        }

        guard let m = fieldsMap else {
            throw ThemeImportError.invalidYAMLStructure
        }

        // Sanitize schemeID for valid Rime YAML key
        let safeID = schemeID
            .replacingOccurrences(of: "[^a-zA-Z0-9_\\-]", with: "_", options: .regularExpression)
            .trimmingCharacters(in: CharacterSet(charactersIn: "_"))
        let finalID = safeID.isEmpty ? "custom_\(Int(Date().timeIntervalSince1970) % 10000)" : safeID

        let base = ThemePresets.wechatLight
        func parseHex(_ key: String, fallback: RimeColor) -> RimeColor {
            guard let node = m[key] else { return fallback }
            if let s = node.stringValue, let c = RimeColor(rimeHex: s) {
                return c
            }
            return fallback
        }

        let csStr = m["color_space"]?.stringValue?.lowercased() ?? "display_p3"
        let colorSpace: RimeColorSpace = (csStr == "srgb") ? .srgb : .displayP3
        let name = m["name"]?.stringValue ?? "导入皮肤 (\(finalID))"
        let author = m["author"]?.stringValue ?? "社区分享"
        let backCol = parseHex("back_color", fallback: base.backColor)

        return RimeColorScheme(
            id: finalID,
            name: name,
            author: author,
            colorSpace: colorSpace,
            backColor: backCol,
            borderColor: parseHex("border_color", fallback: backCol),
            candidateTextColor: parseHex("candidate_text_color", fallback: base.candidateTextColor),
            commentTextColor: parseHex("comment_text_color", fallback: base.commentTextColor),
            labelColor: parseHex("label_color", fallback: base.labelColor),
            hilitedCandidateBackColor: parseHex("hilited_candidate_back_color", fallback: base.hilitedCandidateBackColor),
            hilitedCandidateTextColor: parseHex("hilited_candidate_text_color", fallback: base.hilitedCandidateTextColor),
            hilitedCommentTextColor: parseHex("hilited_comment_text_color", fallback: base.hilitedCommentTextColor),
            hilitedCandidateLabelColor: parseHex("hilited_candidate_label_color", fallback: base.hilitedCandidateLabelColor),
            textColor: parseHex("text_color", fallback: base.textColor),
            hilitedTextColor: parseHex("hilited_text_color", fallback: base.hilitedTextColor),
            cornerRadius: m["corner_radius"]?.doubleValue ?? base.cornerRadius,
            hilitedCornerRadius: m["hilited_corner_radius"]?.doubleValue ?? base.hilitedCornerRadius,
            borderHeight: m["border_height"]?.intValue ?? base.borderHeight,
            borderWidth: m["border_width"]?.intValue ?? base.borderWidth,
            alpha: m["alpha"]?.doubleValue,
            candidateFormat: m["candidate_format"]?.stringValue ?? base.candidateFormat,
            fontFace: m["font_face"]?.stringValue,
            fontPoint: m["font_point"]?.doubleValue,
            labelFontPoint: m["label_font_point"]?.doubleValue,
            commentFontPoint: m["comment_font_point"]?.doubleValue
        )
    }
}

// MARK: - iCloud Drive Sync Path Helper

public enum CloudSyncPaths {
    public static var iCloudDriveRoot: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Mobile Documents/com~apple~CloudDocs")
    }

    public static var isICloudDriveAvailable: Bool {
        var isDir: ObjCBool = false
        return FileManager.default.fileExists(atPath: iCloudDriveRoot.path, isDirectory: &isDir) && isDir.boolValue
    }

    public static func backupsDirectory(useICloud: Bool) -> URL {
        if useICloud && isICloudDriveAvailable {
            return iCloudDriveRoot.appendingPathComponent("SquirrelMate/Backups")
        }
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return appSupport.appendingPathComponent("SquirrelMate/Backups")
    }

    public static func profilesFileURL(useICloud: Bool) -> URL {
        if useICloud && isICloudDriveAvailable {
            return iCloudDriveRoot.appendingPathComponent("SquirrelMate/profiles.json")
        }
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return appSupport.appendingPathComponent("SquirrelMate/profiles.json")
    }
}
