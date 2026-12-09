import Foundation
import AppKit

public enum CandidateListLayout: String, Codable, CaseIterable, Identifiable, Sendable {
    case linear = "linear"
    case stacked = "stacked"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .linear: return "横排单行 (linear)"
        case .stacked: return "竖排列表 (stacked)"
        }
    }
}

public struct RimeColorScheme: Equatable, Hashable, Sendable, Identifiable {
    public var id: String
    public var name: String
    public var author: String
    public var colorSpace: RimeColorSpace

    public var backColor: RimeColor
    public var borderColor: RimeColor?
    public var candidateTextColor: RimeColor
    public var commentTextColor: RimeColor
    public var labelColor: RimeColor
    public var hilitedCandidateBackColor: RimeColor
    public var hilitedCandidateTextColor: RimeColor
    public var hilitedCommentTextColor: RimeColor
    public var hilitedCandidateLabelColor: RimeColor
    public var textColor: RimeColor
    public var hilitedTextColor: RimeColor

    public var cornerRadius: Double
    public var hilitedCornerRadius: Double
    public var borderHeight: Int?
    public var borderWidth: Int?
    public var shadowSize: Int?
    public var alpha: Double?
    public var candidateFormat: String

    // Typography & layout (synchronized via Dual-Write contract)
    public var fontFace: String?
    public var fontPoint: Double?
    public var labelFontFace: String?
    public var labelFontPoint: Double?
    public var commentFontFace: String?
    public var commentFontPoint: Double?
    public var candidateListLayout: CandidateListLayout?
    public var textOrientation: String?
    public var inlinePreedit: Bool?

    /// Preserves any unknown user-defined keys inside `preset_color_schemes/<id>`.
    public var extraFields: YAMLMap

    public init(
        id: String,
        name: String,
        author: String,
        colorSpace: RimeColorSpace = .displayP3,
        backColor: RimeColor,
        borderColor: RimeColor? = nil,
        candidateTextColor: RimeColor,
        commentTextColor: RimeColor,
        labelColor: RimeColor,
        hilitedCandidateBackColor: RimeColor,
        hilitedCandidateTextColor: RimeColor,
        hilitedCommentTextColor: RimeColor,
        hilitedCandidateLabelColor: RimeColor,
        textColor: RimeColor,
        hilitedTextColor: RimeColor,
        cornerRadius: Double = 7,
        hilitedCornerRadius: Double = 7,
        borderHeight: Int? = nil,
        borderWidth: Int? = nil,
        shadowSize: Int? = nil,
        alpha: Double? = nil,
        candidateFormat: String = "[label]\u{2005}[candidate] [comment]",
        fontFace: String? = nil,
        fontPoint: Double? = nil,
        labelFontFace: String? = nil,
        labelFontPoint: Double? = nil,
        commentFontFace: String? = nil,
        commentFontPoint: Double? = nil,
        candidateListLayout: CandidateListLayout? = nil,
        textOrientation: String? = "horizontal",
        inlinePreedit: Bool? = true,
        extraFields: YAMLMap = YAMLMap()
    ) {
        self.id = id
        self.name = name
        self.author = author
        self.colorSpace = colorSpace
        self.backColor = backColor
        self.borderColor = borderColor
        self.candidateTextColor = candidateTextColor
        self.commentTextColor = commentTextColor
        self.labelColor = labelColor
        self.hilitedCandidateBackColor = hilitedCandidateBackColor
        self.hilitedCandidateTextColor = hilitedCandidateTextColor
        self.hilitedCommentTextColor = hilitedCommentTextColor
        self.hilitedCandidateLabelColor = hilitedCandidateLabelColor
        self.textColor = textColor
        self.hilitedTextColor = hilitedTextColor
        self.cornerRadius = cornerRadius
        self.hilitedCornerRadius = hilitedCornerRadius
        self.borderHeight = borderHeight
        self.borderWidth = borderWidth
        self.shadowSize = shadowSize
        self.alpha = alpha
        self.candidateFormat = candidateFormat
        self.fontFace = fontFace
        self.fontPoint = fontPoint
        self.labelFontFace = labelFontFace
        self.labelFontPoint = labelFontPoint
        self.commentFontFace = commentFontFace
        self.commentFontPoint = commentFontPoint
        self.candidateListLayout = candidateListLayout
        self.textOrientation = textOrientation
        self.inlinePreedit = inlinePreedit
        self.extraFields = extraFields
    }

    private static let managedSchemeKeys: Set<String> = [
        "name", "author", "font_face", "font_point",
        "label_font_face", "label_font_point",
        "comment_font_face", "comment_font_point",
        "candidate_format", "candidate_list_layout",
        "text_orientation", "inline_preedit",
        "corner_radius", "hilited_corner_radius",
        "border_height", "border_width", "shadow_size", "alpha",
        "color_space", "back_color", "border_color",
        "candidate_text_color", "comment_text_color", "label_color",
        "hilited_candidate_back_color", "hilited_candidate_text_color",
        "hilited_comment_text_color", "hilited_candidate_label_color",
        "text_color", "hilited_text_color"
    ]

    public static func fromYAMLMap(id: String, map: YAMLMap, fallback: RimeColorScheme? = nil) -> RimeColorScheme {
        let base = fallback ?? ThemePresets.wechatLight
        var scheme = base
        scheme.id = id
        scheme.name = map["name"]?.stringValue ?? fallback?.name ?? id
        scheme.author = map["author"]?.stringValue ?? fallback?.author ?? "Custom"

        if let csRaw = map["color_space"]?.stringValue, let cs = RimeColorSpace(rawValue: csRaw) {
            scheme.colorSpace = cs
        }
        if let c = map["back_color"]?.rimeColorValue { scheme.backColor = c }
        if let c = map["border_color"]?.rimeColorValue { scheme.borderColor = c }
        else if fallback == nil { scheme.borderColor = nil }
        if let c = map["candidate_text_color"]?.rimeColorValue { scheme.candidateTextColor = c }
        if let c = map["comment_text_color"]?.rimeColorValue { scheme.commentTextColor = c }
        if let c = map["label_color"]?.rimeColorValue { scheme.labelColor = c }
        if let c = map["hilited_candidate_back_color"]?.rimeColorValue { scheme.hilitedCandidateBackColor = c }
        if let c = map["hilited_candidate_text_color"]?.rimeColorValue { scheme.hilitedCandidateTextColor = c }
        if let c = map["hilited_comment_text_color"]?.rimeColorValue { scheme.hilitedCommentTextColor = c }
        if let c = map["hilited_candidate_label_color"]?.rimeColorValue { scheme.hilitedCandidateLabelColor = c }
        if let c = map["text_color"]?.rimeColorValue { scheme.textColor = c }
        if let c = map["hilited_text_color"]?.rimeColorValue { scheme.hilitedTextColor = c }

        if let v = map["corner_radius"]?.doubleValue { scheme.cornerRadius = v }
        if let v = map["hilited_corner_radius"]?.doubleValue { scheme.hilitedCornerRadius = v }
        if let v = map["border_height"]?.intValue { scheme.borderHeight = v }
        if let v = map["border_width"]?.intValue { scheme.borderWidth = v }
        if let v = map["shadow_size"]?.intValue { scheme.shadowSize = v }
        if let v = map["alpha"]?.doubleValue { scheme.alpha = v }
        if let v = map["candidate_format"]?.stringValue { scheme.candidateFormat = v }

        if let v = map["font_face"]?.stringValue { scheme.fontFace = v }
        if let v = map["font_point"]?.doubleValue { scheme.fontPoint = v }
        if let v = map["label_font_face"]?.stringValue { scheme.labelFontFace = v }
        if let v = map["label_font_point"]?.doubleValue { scheme.labelFontPoint = v }
        if let v = map["comment_font_face"]?.stringValue { scheme.commentFontFace = v }
        if let v = map["comment_font_point"]?.doubleValue { scheme.commentFontPoint = v }
        if let v = map["candidate_list_layout"]?.stringValue, let layout = CandidateListLayout(rawValue: v) {
            scheme.candidateListLayout = layout
        }
        if let v = map["text_orientation"]?.stringValue { scheme.textOrientation = v }
        if let v = map["inline_preedit"]?.boolValue { scheme.inlinePreedit = v }

        var extras = fallback?.extraFields ?? YAMLMap()
        for entry in map.entries where !managedSchemeKeys.contains(entry.key) {
            extras[entry.key] = entry.value
        }
        scheme.extraFields = extras
        return scheme
    }

    /// Emits a `YAMLMap` synchronized with global typography/layout settings (Squirrel Dual-Write Contract).
    public func toYAMLMap(
        syncedFontFace: String,
        syncedFontPoint: Double,
        syncedLabelFontPoint: Double,
        syncedCommentFontPoint: Double,
        syncedLayout: CandidateListLayout,
        syncedInlinePreedit: Bool,
        syncedCornerRadius: Double,
        syncedHilitedCornerRadius: Double
    ) -> YAMLMap {
        func numberNode(_ v: Double) -> YAMLNode {
            if v.rounded() == v {
                return .int(Int(v))
            }
            return .double(v)
        }

        var m = YAMLMap()
        m["name"] = .string(name, style: .double)
        if !author.isEmpty {
            m["author"] = .string(author, style: .double)
        }
        m["font_face"] = .string(syncedFontFace, style: .double)
        m["font_point"] = numberNode(syncedFontPoint)
        m["label_font_face"] = .string(syncedFontFace, style: .double)
        m["label_font_point"] = numberNode(syncedLabelFontPoint)
        m["comment_font_face"] = .string(syncedFontFace, style: .double)
        m["comment_font_point"] = numberNode(syncedCommentFontPoint)
        m["candidate_format"] = .string(candidateFormat, style: .double)
        m["candidate_list_layout"] = .string(syncedLayout.rawValue, style: .plain)
        m["text_orientation"] = .string(textOrientation ?? "horizontal", style: .plain)
        m["inline_preedit"] = .bool(syncedInlinePreedit)
        m["corner_radius"] = numberNode(syncedCornerRadius)
        m["hilited_corner_radius"] = numberNode(syncedHilitedCornerRadius)

        if let bh = borderHeight { m["border_height"] = .int(bh) }
        if let bw = borderWidth { m["border_width"] = .int(bw) }
        if let ss = shadowSize { m["shadow_size"] = .int(ss) }
        if let alpha { m["alpha"] = numberNode(alpha) }

        m["color_space"] = .string(colorSpace.rawValue, style: .plain)
        m["back_color"] = .hex(backColor.rimeHexString)
        if let borderColor {
            m["border_color"] = .hex(borderColor.rimeHexString)
        }
        m["candidate_text_color"] = .hex(candidateTextColor.rimeHexString)
        m["comment_text_color"] = .hex(commentTextColor.rimeHexString)
        m["label_color"] = .hex(labelColor.rimeHexString)
        m["hilited_candidate_back_color"] = .hex(hilitedCandidateBackColor.rimeHexString)
        m["hilited_candidate_text_color"] = .hex(hilitedCandidateTextColor.rimeHexString)
        m["hilited_comment_text_color"] = .hex(hilitedCommentTextColor.rimeHexString)
        m["hilited_candidate_label_color"] = .hex(hilitedCandidateLabelColor.rimeHexString)
        m["text_color"] = .hex(textColor.rimeHexString)
        m["hilited_text_color"] = .hex(hilitedTextColor.rimeHexString)

        for entry in extraFields.entries where !m.contains(entry.key) {
            m[entry.key] = entry.value
        }
        return m
    }
}

public struct ThemePairPreset: Identifiable, Equatable, Sendable {
    public var id: String { light.id }
    public let title: String
    public let subtitle: String
    public let tag: String
    public let light: RimeColorScheme
    public let dark: RimeColorScheme

    public init(title: String, subtitle: String, tag: String, light: RimeColorScheme, dark: RimeColorScheme) {
        self.title = title
        self.subtitle = subtitle
        self.tag = tag
        self.light = light
        self.dark = dark
    }
}

public enum ThemePresets {
    private static func c(_ hex: String) -> RimeColor {
        RimeColor(rimeHex: hex)!
    }

    // 1. 高仿微信输入法 (wechat / wechat_dark)
    public static let wechatLight = RimeColorScheme(
        id: "wechat",
        name: "高仿微信输入法",
        author: "Lufs X <i@isteed.cc>",
        colorSpace: .displayP3,
        backColor: c("0xFFFFFF"),
        borderColor: c("0xFFFFFF"),
        candidateTextColor: c("0x444444"),
        commentTextColor: c("0x8E8E8E"),
        labelColor: c("0x888785"),
        hilitedCandidateBackColor: c("0x7BAE4F"),
        hilitedCandidateTextColor: c("0xFFFFFF"),
        hilitedCommentTextColor: c("0xF0F0F0"),
        hilitedCandidateLabelColor: c("0xFFFFFF"),
        textColor: c("0xFFFFFF"),
        hilitedTextColor: c("0xD8000000"),
        cornerRadius: 7,
        hilitedCornerRadius: 7,
        borderHeight: -2,
        candidateFormat: "[label]\u{2005}[candidate] [comment]"
    )

    public static let wechatDark = RimeColorScheme(
        id: "wechat_dark",
        name: "高仿暗色微信输入法",
        author: "Lufs X <i@isteed.cc>",
        colorSpace: .displayP3,
        backColor: c("0x151515"),
        borderColor: c("0x151515"),
        candidateTextColor: c("0xB9B9B9"),
        commentTextColor: c("0x8E8E8E"),
        labelColor: c("0x888785"),
        hilitedCandidateBackColor: c("0x74A54B"),
        hilitedCandidateTextColor: c("0xFFFFFF"),
        hilitedCommentTextColor: c("0xF0F0F0"),
        hilitedCandidateLabelColor: c("0xFFFFFF"),
        textColor: c("0xFFFFFF"),
        hilitedTextColor: c("0x777777"),
        cornerRadius: 7,
        hilitedCornerRadius: 7,
        borderHeight: -2,
        candidateFormat: "[label]\u{2005}[candidate] [comment]"
    )

    // 2. macOS 14 原生 (macos14 / macos14_dark)
    public static let macos14Light = RimeColorScheme(
        id: "macos14",
        name: "macOS 14 亮色",
        author: "Lufs X <i@isteed.cc>",
        colorSpace: .displayP3,
        backColor: c("0xE7E8EA"),
        borderColor: c("0xE7E8EA"),
        candidateTextColor: c("0x464647"),
        commentTextColor: c("0x3F000000"),
        labelColor: c("0x7F7F7F"),
        hilitedCandidateBackColor: c("0xD05925"),
        hilitedCandidateTextColor: c("0xFFFFFF"),
        hilitedCommentTextColor: c("0xDCDCDC"),
        hilitedCandidateLabelColor: c("0xFFFFFF"),
        textColor: c("0x3F000000"),
        hilitedTextColor: c("0xD8000000"),
        cornerRadius: 7,
        hilitedCornerRadius: 6,
        borderHeight: -2,
        borderWidth: 2,
        candidateFormat: "[label]\u{2004}[candidate] [comment]"
    )

    public static let macos14Dark = RimeColorScheme(
        id: "macos14_dark",
        name: "macOS 14 暗色",
        author: "Lufs X <i@isteed.cc>",
        colorSpace: .displayP3,
        backColor: c("0x555557"),
        borderColor: c("0x0C0C0C"),
        candidateTextColor: c("0xEEEEEE"),
        commentTextColor: c("0x80FFFFFF"),
        labelColor: c("0x7C7C7C"),
        hilitedCandidateBackColor: c("0xCA5824"),
        hilitedCandidateTextColor: c("0xFFFFFF"),
        hilitedCommentTextColor: c("0xF0F0F0"),
        hilitedCandidateLabelColor: c("0xFFFFFF"),
        textColor: c("0x3F000000"),
        hilitedTextColor: c("0xD8000000"),
        cornerRadius: 7,
        hilitedCornerRadius: 6,
        borderHeight: -2,
        borderWidth: 2,
        candidateFormat: "[label]\u{2004}[candidate] [comment]"
    )

    // 3. 极简冷漠 Apathy (apathy / mojave_dark)
    public static let apathyLight = RimeColorScheme(
        id: "apathy",
        name: "冷漠／Apathy",
        author: "LIANG Hai",
        colorSpace: .srgb,
        backColor: c("0xFFFFFF"),
        borderColor: nil,
        candidateTextColor: c("0xD8000000"),
        commentTextColor: c("0x999999"),
        labelColor: c("0xE5555555"),
        hilitedCandidateBackColor: c("0xFFF0E4"),
        hilitedCandidateTextColor: c("0xEE6E00"),
        hilitedCommentTextColor: c("0x999999"),
        hilitedCandidateLabelColor: c("0xF4994C"),
        textColor: c("0x424242"),
        hilitedTextColor: c("0xD8000000"),
        cornerRadius: 5,
        hilitedCornerRadius: 4,
        alpha: 0.95,
        candidateFormat: "[label]\u{2005}[candidate] [comment]"
    )

    public static let mojaveDark = RimeColorScheme(
        id: "mojave_dark",
        name: "沙漠夜／Mojave Dark",
        author: "xiehuc <xiehuc@gmail.com>",
        colorSpace: .srgb,
        backColor: c("0x252320"),
        borderColor: c("0x020202"),
        candidateTextColor: c("0xDEDDDD"),
        commentTextColor: c("0x888785"),
        labelColor: c("0x888785"),
        hilitedCandidateBackColor: c("0xCB5D00"),
        hilitedCandidateTextColor: c("0xFFFFFF"),
        hilitedCommentTextColor: c("0xDEDDDD"),
        hilitedCandidateLabelColor: c("0xFFFFFF"),
        textColor: c("0xDEDDDD"),
        hilitedTextColor: c("0xDEDDDD"),
        cornerRadius: 5,
        hilitedCornerRadius: 3,
        borderHeight: 6,
        borderWidth: 6,
        candidateFormat: "[label]\u{2005}[candidate] [comment]"
    )

    // 4. 文文 Ayaya (ayaya / ayaya_dark)
    public static let ayayaLight = RimeColorScheme(
        id: "ayaya",
        name: "文文／Ayaya",
        author: "Lufs X <i@isteed.cc>",
        colorSpace: .displayP3,
        backColor: c("0xFFFFFF"),
        borderColor: c("0xECE4FC"),
        candidateTextColor: c("0x121212"),
        commentTextColor: c("0x8E8E8E"),
        labelColor: c("0x888785"),
        hilitedCandidateBackColor: c("0xECE4FC"),
        hilitedCandidateTextColor: c("0x7A40EC"),
        hilitedCommentTextColor: c("0x8E8E8E"),
        hilitedCandidateLabelColor: c("0xB18FF4"),
        textColor: c("0x8100EB"),
        hilitedTextColor: c("0xD8000000"),
        cornerRadius: 5,
        hilitedCornerRadius: 4,
        alpha: 0.95,
        candidateFormat: "[label]\u{2005}[candidate] [comment]"
    )

    public static let ayayaDark = RimeColorScheme(
        id: "ayaya_dark",
        name: "文文暗色／Ayaya Dark",
        author: "Lufs X <i@isteed.cc>",
        colorSpace: .displayP3,
        backColor: c("0x161618"),
        borderColor: c("0x2C1E3C"),
        candidateTextColor: c("0xD2D2D2"),
        commentTextColor: c("0x8E8E8E"),
        labelColor: c("0x888785"),
        hilitedCandidateBackColor: c("0x2C1E3C"),
        hilitedCandidateTextColor: c("0x9E6BFF"),
        hilitedCommentTextColor: c("0x8E8E8E"),
        hilitedCandidateLabelColor: c("0x9E6BFF"),
        textColor: c("0x8100EB"),
        hilitedTextColor: c("0xFFFFFF"),
        cornerRadius: 5,
        hilitedCornerRadius: 4,
        alpha: 0.95,
        candidateFormat: "[label]\u{2005}[candidate] [comment]"
    )

    // 5. 灵梦 Reimu (reimu / reimu_dark)
    public static let reimuLight = RimeColorScheme(
        id: "reimu",
        name: "灵梦／Reimu",
        author: "Lufs X <i@isteed.cc>",
        colorSpace: .displayP3,
        backColor: c("0xF5FCFD"),
        borderColor: nil,
        candidateTextColor: c("0x282C32"),
        commentTextColor: c("0x717172"),
        labelColor: c("0x888785"),
        hilitedCandidateBackColor: c("0xF5FCFD"),
        hilitedCandidateTextColor: c("0x4F00E5"),
        hilitedCommentTextColor: c("0x9F9CF2"),
        hilitedCandidateLabelColor: c("0x4F00E5"),
        textColor: c("0x6B54E9"),
        hilitedTextColor: c("0xD8000000"),
        cornerRadius: 7,
        hilitedCornerRadius: 6,
        borderHeight: 1,
        borderWidth: 1,
        shadowSize: 2,
        alpha: 0.95,
        candidateFormat: "[label]\u{2005}[candidate] [comment]"
    )

    public static let reimuDark = RimeColorScheme(
        id: "reimu_dark",
        name: "灵梦暗色／Reimu Dark",
        author: "Lufs X <i@isteed.cc>",
        colorSpace: .displayP3,
        backColor: c("0x121614"),
        borderColor: c("0x121614"),
        candidateTextColor: c("0xC0C0C0"),
        commentTextColor: c("0x717172"),
        labelColor: c("0x717172"),
        hilitedCandidateBackColor: c("0x1E2420"),
        hilitedCandidateTextColor: c("0x6B47FF"),
        hilitedCommentTextColor: c("0x7772AF"),
        hilitedCandidateLabelColor: c("0x6B47FF"),
        textColor: c("0x6B54E9"),
        hilitedTextColor: c("0xFFFFFF"),
        cornerRadius: 7,
        hilitedCornerRadius: 6,
        borderHeight: 1,
        borderWidth: 1,
        shadowSize: 2,
        alpha: 0.95,
        candidateFormat: "[label]\u{2005}[candidate] [comment]"
    )

    // 6. 纯粹的形式 Rime 经典 (purity_of_essence / purity_of_form_custom)
    public static let purityLight = RimeColorScheme(
        id: "purity_of_essence",
        name: "纯粹的本质／Purity of Essence",
        author: "佛振",
        colorSpace: .srgb,
        backColor: c("0xFAFAFA"),
        borderColor: nil,
        candidateTextColor: c("0x000000"),
        commentTextColor: c("0x808080"),
        labelColor: c("0x888888"),
        hilitedCandidateBackColor: c("0x444444"),
        hilitedCandidateTextColor: c("0xEEEEEE"),
        hilitedCommentTextColor: c("0xBBBBBB"),
        hilitedCandidateLabelColor: c("0xCCCCCC"),
        textColor: c("0x2C2CCC"),
        hilitedTextColor: c("0x000000"),
        cornerRadius: 10,
        hilitedCornerRadius: 6,
        candidateFormat: "[label]\u{2005}[candidate] [comment]"
    )

    public static let purityDark = RimeColorScheme(
        id: "purity_of_form_custom",
        name: "纯粹的形式／Purity of Form",
        author: "雨過之後、佛振",
        colorSpace: .srgb,
        backColor: c("0x545554"),
        borderColor: nil,
        candidateTextColor: c("0xEEEEEE"),
        commentTextColor: c("0x808080"),
        labelColor: c("0xBBBBBB"),
        hilitedCandidateBackColor: c("0xE3E3E3"),
        hilitedCandidateTextColor: c("0x000000"),
        hilitedCommentTextColor: c("0x808080"),
        hilitedCandidateLabelColor: c("0x4C4C4C"),
        textColor: c("0x808080"),
        hilitedTextColor: c("0xEEEEEE"),
        cornerRadius: 10,
        hilitedCornerRadius: 6,
        candidateFormat: "[label]\u{2005}[candidate] [comment]"
    )

    public static let curatedPairs: [ThemePairPreset] = [
        ThemePairPreset(
            title: "高仿微信输入法",
            subtitle: "微信绿高亮色块，清爽温润",
            tag: "最受欢迎",
            light: wechatLight,
            dark: wechatDark
        ),
        ThemePairPreset(
            title: "macOS 14 原生",
            subtitle: "还原 Sonoma 系统灰底与强调蓝",
            tag: "原生质感",
            light: macos14Light,
            dark: macos14Dark
        ),
        ThemePairPreset(
            title: "极简冷漠 Apathy",
            subtitle: "浅蓝微底配沙漠夜暗色搭档",
            tag: "清爽极简",
            light: apathyLight,
            dark: mojaveDark
        ),
        ThemePairPreset(
            title: "文文 Ayaya",
            subtitle: "柔和樱粉紫高对比现代风",
            tag: "高颜值",
            light: ayayaLight,
            dark: ayayaDark
        ),
        ThemePairPreset(
            title: "灵梦 Reimu",
            subtitle: "纯净底色配绯红紫无框文字高亮",
            tag: "无色块",
            light: reimuLight,
            dark: reimuDark
        ),
        ThemePairPreset(
            title: "纯粹的形式 Rime",
            subtitle: "佛振经典黑白灰隽永配色",
            tag: "雾凇经典",
            light: purityLight,
            dark: purityDark
        )
    ]

    public static let allBuiltInSchemes: [String: RimeColorScheme] = {
        var dict: [String: RimeColorScheme] = [:]
        for pair in curatedPairs {
            dict[pair.light.id] = pair.light
            dict[pair.dark.id] = pair.dark
        }
        return dict
    }()
}

// MARK: - Font Helper

public struct InstalledFontItem: Identifiable, Hashable, Sendable {
    public var id: String { postScriptName }
    public let familyName: String
    public let displayName: String
    public let postScriptName: String

    public init(familyName: String, displayName: String, postScriptName: String) {
        self.familyName = familyName
        self.displayName = displayName
        self.postScriptName = postScriptName
    }
}

public enum FontHelper {
    public static let wenKaiPostScript = "LXGWWenKai-Regular"
    public static let pingFangPostScript = "PingFangSC-Regular"

    public static func isFontInstalled(_ postScriptName: String) -> Bool {
        guard !postScriptName.isEmpty else { return true }
        return NSFont(name: postScriptName, size: 14) != nil
    }

    /// Builds a Rime `font_face` string with automatic `, PingFangSC-Regular` Chinese fallback.
    public static func makeRimeFontFace(primaryPostScript: String) -> String {
        let trimmed = primaryPostScript.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            return ""
        }
        if trimmed == pingFangPostScript || trimmed.contains(pingFangPostScript) {
            return trimmed
        }
        return "\(trimmed), \(pingFangPostScript)"
    }

    /// Extracts the primary PostScript font token from a comma-separated `font_face` chain.
    public static func primaryPostScriptName(from rimeFontFace: String) -> String {
        let first = rimeFontFace.split(separator: ",").first.map(String.init) ?? ""
        return first.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Resolves a comma-separated Rime `font_face` chain to the first installed `NSFont`, or system font if `""`.
    public static func resolveNSFont(rimeFontFace: String, size: CGFloat, weight: NSFont.Weight = .regular) -> NSFont {
        let candidates = rimeFontFace
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        for name in candidates {
            if let font = NSFont(name: name, size: size) {
                return font
            }
        }
        return NSFont.systemFont(ofSize: size, weight: weight)
    }

    @MainActor
    public static func scanInstalledFonts() -> [InstalledFontItem] {
        let manager = NSFontManager.shared
        let families = manager.availableFontFamilies.sorted()
        var results: [InstalledFontItem] = []
        var seen = Set<String>()

        for family in families {
            guard let members = manager.availableMembers(ofFontFamily: family),
                  let firstMember = members.first,
                  let psName = firstMember[0] as? String else {
                continue
            }
            // Prefer Regular weight member if present
            var chosenPS = psName
            for member in members {
                if let style = member[1] as? String,
                   let memberPS = member[0] as? String,
                   (style.lowercased() == "regular" || style == "常规体" || style == "标准体") {
                    chosenPS = memberPS
                    break
                }
            }
            guard !seen.contains(chosenPS) else { continue }
            seen.insert(chosenPS)

            let localizedFamily = manager.localizedName(forFamily: family, face: nil)
            results.append(
                InstalledFontItem(
                    familyName: family,
                    displayName: localizedFamily.isEmpty ? family : localizedFamily,
                    postScriptName: chosenPS
                )
            )
        }
        return results.sorted { $0.displayName.localizedStandardCompare($1.displayName) == .orderedAscending }
    }
}
