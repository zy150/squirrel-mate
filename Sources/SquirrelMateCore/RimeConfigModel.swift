import Foundation

public struct EnvironmentDiagnosis: Equatable, Sendable {
    public var squirrelAppPath: String
    public var squirrelInstalled: Bool
    public var squirrelVersion: String?
    public var rimeDirectory: URL
    public var rimeDirectoryExists: Bool
    public var isSandboxMode: Bool
    public var rimeIceInstalled: Bool
    public var rimeIceVersion: String?
    public var rimeFrostInstalled: Bool
    public var installedDictName: String?
    public var installedDictVersion: String?
    public var wanxiangGramInstalled: Bool
    public var wanxiangGramSizeBytes: Int64

    public init(
        squirrelAppPath: String = "/Library/Input Methods/Squirrel.app",
        squirrelInstalled: Bool = false,
        squirrelVersion: String? = nil,
        rimeDirectory: URL,
        rimeDirectoryExists: Bool = false,
        isSandboxMode: Bool = false,
        rimeIceInstalled: Bool = false,
        rimeIceVersion: String? = nil,
        rimeFrostInstalled: Bool = false,
        installedDictName: String? = nil,
        installedDictVersion: String? = nil,
        wanxiangGramInstalled: Bool = false,
        wanxiangGramSizeBytes: Int64 = 0
    ) {
        self.squirrelAppPath = squirrelAppPath
        self.squirrelInstalled = squirrelInstalled
        self.squirrelVersion = squirrelVersion
        self.rimeDirectory = rimeDirectory
        self.rimeDirectoryExists = rimeDirectoryExists
        self.isSandboxMode = isSandboxMode
        self.rimeIceInstalled = rimeIceInstalled
        self.rimeIceVersion = rimeIceVersion
        self.rimeFrostInstalled = rimeFrostInstalled
        self.installedDictName = installedDictName
        self.installedDictVersion = installedDictVersion
        self.wanxiangGramInstalled = wanxiangGramInstalled
        self.wanxiangGramSizeBytes = wanxiangGramSizeBytes
    }

    public var formattedGramSize: String {
        guard wanxiangGramSizeBytes > 0 else { return "未安装" }
        let mb = Double(wanxiangGramSizeBytes) / (1024.0 * 1024.0)
        return String(format: "%.1f MB", mb)
    }
}

public struct PerAppOption: Equatable, Hashable, Sendable, Identifiable {
    public var id: String { bundleID }
    public var bundleID: String
    public var asciiMode: Bool
    public var noInline: Bool

    public init(bundleID: String, asciiMode: Bool = false, noInline: Bool = false) {
        self.bundleID = bundleID
        self.asciiMode = asciiMode
        self.noInline = noInline
    }
}

public struct RimeConfigState: Equatable, Sendable {
    // Panel 1: Engine & Schemas
    public var primarySchemaID: String
    public var secondarySchemaIDs: [String]
    public var syncDoublePinyinAuxSchemas: Bool
    public var keepRawDoublePinyinPreedit: Bool
    public var enableWanxiangGrammar: Bool

    // Panel 2: Appearance & Skins
    public var lightSchemeID: String
    public var darkSchemeID: String
    public var schemes: [String: RimeColorScheme]
    public var fontFace: String
    public var fontPoint: Double
    public var labelFontPoint: Double
    public var commentFontPoint: Double
    public var candidateLayout: CandidateListLayout
    public var inlinePreedit: Bool
    public var cornerRadius: Double
    public var hilitedCornerRadius: Double
    public var translucency: Bool
    public var mutualExclusive: Bool
    public var showPaging: Bool
    public var lineSpacing: Int
    public var spacing: Int
    public var shadowSize: Int

    // Panel 3: Typing Habits & Fuzzy Pinyin
    public var pageSize: Int
    public var memorizeSize: Bool
    public var leftShiftBehavior: ShiftSwitchBehavior
    public var enableCommaPeriodPaging: Bool
    public var enabledFuzzyGroups: Set<FuzzyPinyinGroup>
    public var enabledBuiltInTypoGroups: Set<BuiltInTypoGroup>
    public var enabledExtendedTypoGroups: Set<ExtendedTypoGroup>

    // Panel 4: Per-App Auto-English
    public var appOptions: [String: PerAppOption]

    // Raw AST storage for lossless round-trip preservation of unknown user keys
    public var rawDefaultCustom: YAMLNode
    public var rawSquirrelCustom: YAMLNode
    public var rawSchemaCustoms: [String: YAMLNode]
    public var baseRimeIceAlgebra: [String]

    public init(
        primarySchemaID: String = "rime_ice",
        secondarySchemaIDs: [String] = [],
        syncDoublePinyinAuxSchemas: Bool = true,
        keepRawDoublePinyinPreedit: Bool = false,
        enableWanxiangGrammar: Bool = false,
        lightSchemeID: String = "wechat",
        darkSchemeID: String = "wechat_dark",
        schemes: [String: RimeColorScheme] = ThemePresets.allBuiltInSchemes,
        fontFace: String = "LXGWWenKai-Regular, PingFangSC-Regular",
        fontPoint: Double = 16,
        labelFontPoint: Double = 12,
        commentFontPoint: Double = 12,
        candidateLayout: CandidateListLayout = .linear,
        inlinePreedit: Bool = true,
        cornerRadius: Double = 7,
        hilitedCornerRadius: Double = 7,
        translucency: Bool = true,
        mutualExclusive: Bool = true,
        showPaging: Bool = false,
        lineSpacing: Int = 5,
        spacing: Int = 8,
        shadowSize: Int = 0,
        pageSize: Int = 7,
        memorizeSize: Bool = false,
        leftShiftBehavior: ShiftSwitchBehavior = .commitCode,
        enableCommaPeriodPaging: Bool = false,
        enabledFuzzyGroups: Set<FuzzyPinyinGroup> = [],
        enabledBuiltInTypoGroups: Set<BuiltInTypoGroup> = Set(BuiltInTypoGroup.allCases),
        enabledExtendedTypoGroups: Set<ExtendedTypoGroup> = [],
        appOptions: [String: PerAppOption] = [:],
        rawDefaultCustom: YAMLNode = .map(YAMLMap()),
        rawSquirrelCustom: YAMLNode = .map(YAMLMap()),
        rawSchemaCustoms: [String: YAMLNode] = [:],
        baseRimeIceAlgebra: [String] = RimeIceBaseAlgebra.fallbackBaseRules
    ) {
        self.primarySchemaID = primarySchemaID
        self.secondarySchemaIDs = secondarySchemaIDs
        self.syncDoublePinyinAuxSchemas = syncDoublePinyinAuxSchemas
        self.keepRawDoublePinyinPreedit = keepRawDoublePinyinPreedit
        self.enableWanxiangGrammar = enableWanxiangGrammar
        self.lightSchemeID = lightSchemeID
        self.darkSchemeID = darkSchemeID
        self.schemes = schemes
        self.fontFace = fontFace
        self.fontPoint = fontPoint
        self.labelFontPoint = labelFontPoint
        self.commentFontPoint = commentFontPoint
        self.candidateLayout = candidateLayout
        self.inlinePreedit = inlinePreedit
        self.cornerRadius = cornerRadius
        self.hilitedCornerRadius = hilitedCornerRadius
        self.translucency = translucency
        self.mutualExclusive = mutualExclusive
        self.showPaging = showPaging
        self.lineSpacing = lineSpacing
        self.spacing = spacing
        self.shadowSize = shadowSize
        self.pageSize = pageSize
        self.memorizeSize = memorizeSize
        self.leftShiftBehavior = leftShiftBehavior
        self.enableCommaPeriodPaging = enableCommaPeriodPaging
        self.enabledFuzzyGroups = enabledFuzzyGroups
        self.enabledBuiltInTypoGroups = enabledBuiltInTypoGroups
        self.enabledExtendedTypoGroups = enabledExtendedTypoGroups
        self.appOptions = appOptions
        self.rawDefaultCustom = rawDefaultCustom
        self.rawSquirrelCustom = rawSquirrelCustom
        self.rawSchemaCustoms = rawSchemaCustoms
        self.baseRimeIceAlgebra = baseRimeIceAlgebra
    }

    public var activeLightScheme: RimeColorScheme {
        schemes[lightSchemeID] ?? ThemePresets.wechatLight
    }

    public var activeDarkScheme: RimeColorScheme {
        schemes[darkSchemeID] ?? ThemePresets.wechatDark
    }

    public var isPrimaryDoublePinyin: Bool {
        RimeSchemaCatalog.descriptor(for: primarySchemaID).isDoublePinyin
    }

    public var activeSchemaCustomFileName: String {
        "\(primarySchemaID).custom.yaml"
    }

    /// Custom schemes discovered in user's existing `squirrel.custom.yaml` that are not part of the 12 built-in presets.
    public var customUserSchemes: [RimeColorScheme] {
        schemes.values
            .filter { ThemePresets.allBuiltInSchemes[$0.id] == nil }
            .sorted { $0.id < $1.id }
    }
}

public struct GeneratedPatchFiles: Equatable, Sendable {
    public let defaultCustomYAML: String
    public let squirrelCustomYAML: String
    public let activeSchemaFileName: String
    public let activeSchemaCustomYAML: String
    public let meltEngCustomYAML: String?
    public let radicalPinyinCustomYAML: String?

    public init(
        defaultCustomYAML: String,
        squirrelCustomYAML: String,
        activeSchemaFileName: String,
        activeSchemaCustomYAML: String,
        meltEngCustomYAML: String? = nil,
        radicalPinyinCustomYAML: String? = nil
    ) {
        self.defaultCustomYAML = defaultCustomYAML
        self.squirrelCustomYAML = squirrelCustomYAML
        self.activeSchemaFileName = activeSchemaFileName
        self.activeSchemaCustomYAML = activeSchemaCustomYAML
        self.meltEngCustomYAML = meltEngCustomYAML
        self.radicalPinyinCustomYAML = radicalPinyinCustomYAML
    }
}

// MARK: - Unified Line Diff Engine

public enum YAMLDiffKind: String, Equatable, Sendable {
    case unchanged
    case added
    case removed
}

public struct YAMLDiffLine: Identifiable, Equatable, Sendable {
    public let id: Int
    public let kind: YAMLDiffKind
    public let text: String

    public init(id: Int, kind: YAMLDiffKind, text: String) {
        self.id = id
        self.kind = kind
        self.text = text
    }

    public var prefixSymbol: String {
        switch kind {
        case .unchanged: return " "
        case .added: return "+"
        case .removed: return "-"
        }
    }
}

public enum YAMLDiffEngine {
    public static func diff(oldText: String, newText: String) -> [YAMLDiffLine] {
        let oldLines = splitLines(oldText)
        let newLines = splitLines(newText)
        let m = oldLines.count
        let n = newLines.count

        // LCS DP table (config files are typically 10..200 lines, so O(m*n) is <0.2ms)
        var dp = Array(repeating: Array(repeating: 0, count: n + 1), count: m + 1)
        if m > 0 && n > 0 {
            for i in stride(from: m - 1, through: 0, by: -1) {
                for j in stride(from: n - 1, through: 0, by: -1) {
                    if oldLines[i] == newLines[j] {
                        dp[i][j] = dp[i + 1][j + 1] + 1
                    } else {
                        dp[i][j] = max(dp[i + 1][j], dp[i][j + 1])
                    }
                }
            }
        }

        var result: [YAMLDiffLine] = []
        var i = 0
        var j = 0
        var nextID = 0
        while i < m && j < n {
            if oldLines[i] == newLines[j] {
                result.append(YAMLDiffLine(id: nextID, kind: .unchanged, text: oldLines[i]))
                i += 1
                j += 1
            } else if dp[i + 1][j] >= dp[i][j + 1] {
                result.append(YAMLDiffLine(id: nextID, kind: .removed, text: oldLines[i]))
                i += 1
            } else {
                result.append(YAMLDiffLine(id: nextID, kind: .added, text: newLines[j]))
                j += 1
            }
            nextID += 1
        }
        while i < m {
            result.append(YAMLDiffLine(id: nextID, kind: .removed, text: oldLines[i]))
            i += 1
            nextID += 1
        }
        while j < n {
            result.append(YAMLDiffLine(id: nextID, kind: .added, text: newLines[j]))
            j += 1
            nextID += 1
        }
        return result
    }

    private static func splitLines(_ text: String) -> [String] {
        let trimmed = text.hasSuffix("\n") ? String(text.dropLast()) : text
        if trimmed.isEmpty { return [] }
        return trimmed.components(separatedBy: "\n")
    }
}
