import Foundation

public struct RimeSchemaDescriptor: Identifiable, Equatable, Hashable, Sendable {
    public let id: String
    public let name: String
    public let subtitle: String
    public let isDoublePinyin: Bool
    /// Corresponding `algebra_<suffix>` anchor in `melt_eng.schema.yaml` & `radical_pinyin.schema.yaml`.
    public let rimeIceAlgebraAnchor: String?

    public init(id: String, name: String, subtitle: String, isDoublePinyin: Bool, rimeIceAlgebraAnchor: String?) {
        self.id = id
        self.name = name
        self.subtitle = subtitle
        self.isDoublePinyin = isDoublePinyin
        self.rimeIceAlgebraAnchor = rimeIceAlgebraAnchor
    }
}

public enum RimeSchemaCatalog {
    public static let rimeIce = RimeSchemaDescriptor(
        id: "rime_ice",
        name: "雾凇拼音（全拼）",
        subtitle: "推荐主流全拼用户，词库鲜活，支持超级简拼与纠错",
        isDoublePinyin: false,
        rimeIceAlgebraAnchor: "algebra_rime_ice"
    )

    public static let doublePinyinSchemas: [RimeSchemaDescriptor] = [
        RimeSchemaDescriptor(
            id: "double_pinyin_flypy",
            name: "小鹤双拼",
            subtitle: "国内最流行双拼键位，手感均衡重码低",
            isDoublePinyin: true,
            rimeIceAlgebraAnchor: "algebra_double_pinyin_flypy"
        ),
        RimeSchemaDescriptor(
            id: "double_pinyin",
            name: "自然码双拼",
            subtitle: "双拼经典鼻祖键位，小鹤/搜狗的重要前身",
            isDoublePinyin: true,
            rimeIceAlgebraAnchor: "algebra_double_pinyin"
        ),
        RimeSchemaDescriptor(
            id: "double_pinyin_mspy",
            name: "微软双拼",
            subtitle: "Windows 系统内置双拼方案迁移首选",
            isDoublePinyin: true,
            rimeIceAlgebraAnchor: "algebra_double_pinyin_mspy"
        ),
        RimeSchemaDescriptor(
            id: "double_pinyin_sogou",
            name: "搜狗双拼",
            subtitle: "搜狗输入法默认双拼键位无缝衔接",
            isDoublePinyin: true,
            rimeIceAlgebraAnchor: "algebra_double_pinyin_sogou"
        ),
        RimeSchemaDescriptor(
            id: "double_pinyin_abc",
            name: "智能 ABC 双拼",
            subtitle: "经典智能 ABC 双拼键位布局",
            isDoublePinyin: true,
            rimeIceAlgebraAnchor: "algebra_double_pinyin_abc"
        ),
        RimeSchemaDescriptor(
            id: "double_pinyin_ziguang",
            name: "紫光双拼",
            subtitle: "紫光华宇拼音双拼键位布局",
            isDoublePinyin: true,
            rimeIceAlgebraAnchor: "algebra_double_pinyin_ziguang"
        ),
        RimeSchemaDescriptor(
            id: "double_pinyin_jiajia",
            name: "拼音加加双拼",
            subtitle: "拼音加加经典双拼键位布局",
            isDoublePinyin: true,
            rimeIceAlgebraAnchor: "algebra_double_pinyin_jiajia"
        )
    ]

    public static let allSelectableSchemas: [RimeSchemaDescriptor] = [rimeIce] + doublePinyinSchemas

    public static func descriptor(for schemaID: String) -> RimeSchemaDescriptor {
        if let found = allSelectableSchemas.first(where: { $0.id == schemaID }) {
            return found
        }
        switch schemaID {
        case "luna_pinyin_simp":
            return RimeSchemaDescriptor(id: schemaID, name: "朙月拼音·简化字", subtitle: "鼠须管出厂内置简体全拼", isDoublePinyin: false, rimeIceAlgebraAnchor: nil)
        case "luna_pinyin":
            return RimeSchemaDescriptor(id: schemaID, name: "朙月拼音（繁体）", subtitle: "鼠须管出厂内置传统全拼", isDoublePinyin: false, rimeIceAlgebraAnchor: nil)
        case "t9":
            return RimeSchemaDescriptor(id: schemaID, name: "雾凇九宫格 (T9)", subtitle: "九键拼音方案", isDoublePinyin: false, rimeIceAlgebraAnchor: nil)
        default:
            return RimeSchemaDescriptor(id: schemaID, name: schemaID, subtitle: "用户自定义输入方案", isDoublePinyin: schemaID.hasPrefix("double_pinyin"), rimeIceAlgebraAnchor: nil)
        }
    }
}

public enum ShiftSwitchBehavior: String, CaseIterable, Identifiable, Codable, Sendable {
    case commitCode = "commit_code"
    case commitText = "commit_text"
    case inlineAscii = "inline_ascii"
    case clear = "clear"
    case noop = "noop"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .commitCode: return "上屏已输英文字母并切英文 (commit_code · 推荐)"
        case .commitText: return "上屏第一候选汉字并切英文 (commit_text)"
        case .inlineAscii: return "临时英文输入，回车后回中文 (inline_ascii)"
        case .clear: return "清空未上屏拼音并切英文 (clear)"
        case .noop: return "禁用左 Shift 切换中英 (noop · 防误触)"
        }
    }
}

// MARK: - Fuzzy Pinyin Rules

public enum FuzzyPinyinGroup: String, CaseIterable, Identifiable, Codable, Sendable {
    case zh_z
    case ch_c
    case sh_s
    case n_l
    case f_h
    case an_ang
    case en_eng
    case in_ing

    public var id: String { rawValue }

    public var isInitialConsonant: Bool {
        switch self {
        case .zh_z, .ch_c, .sh_s, .n_l, .f_h: return true
        case .an_ang, .en_eng, .in_ing: return false
        }
    }

    public var title: String {
        switch self {
        case .zh_z: return "zh ↔ z（平翘舌不分）"
        case .ch_c: return "ch ↔ c（平翘舌不分）"
        case .sh_s: return "sh ↔ s（平翘舌不分）"
        case .n_l: return "n ↔ l（鼻边音不分）"
        case .f_h: return "f ↔ h（唇齿/舌根音不分）"
        case .an_ang: return "an ↔ ang（前后鼻音不分）"
        case .en_eng: return "en ↔ eng（前后鼻音不分）"
        case .in_ing: return "in ↔ ing（前后鼻音不分）"
        }
    }

    public var exampleText: String {
        switch self {
        case .zh_z: return "例：输入 zong 也能出「中」，输入 zhong 也能出「总」"
        case .ch_c: return "例：输入 ceng 也能出「成」，输入 cheng 也能出「层」"
        case .sh_s: return "例：输入 si 也能出「是」，输入 shi 也能出「四」"
        case .n_l: return "例：输入 nai 也能出「来」，输入 lai 也能出「奶」"
        case .f_h: return "例：输入 fu 也能出「湖」，输入 hu 也能出「福」"
        case .an_ang: return "例：输入 ban 也能出「帮」，输入 bang 也能出「班」"
        case .en_eng: return "例：输入 fen 也能出「风」，输入 feng 也能出「分」"
        case .in_ing: return "例：输入 xin 也能出「星」，输入 xing 也能出「心」"
        }
    }

    public var algebraRules: [String] {
        switch self {
        case .zh_z:
            return ["derive/^zh/z/", "derive/^z([^h])/zh$1/"]
        case .ch_c:
            return ["derive/^ch/c/", "derive/^c([^h])/ch$1/"]
        case .sh_s:
            return ["derive/^sh/s/", "derive/^s([^h])/sh$1/"]
        case .n_l:
            return ["derive/^n/l/", "derive/^l/n/"]
        case .f_h:
            return ["derive/^f/h/", "derive/^h/f/"]
        case .an_ang:
            return ["derive/ang$/an/", "derive/an$/ang/"]
        case .en_eng:
            return ["derive/eng$/en/", "derive/en$/eng/"]
        case .in_ing:
            return ["derive/ing$/in/", "derive/in$/ing/"]
        }
    }

    public static let initialAbbrevCompletionRule = "abbrev/^([a-z]).+$/$1/"
}

// MARK: - Typo Auto-Correction Rules

public enum BuiltInTypoGroup: String, CaseIterable, Identifiable, Codable, Sendable {
    case ao_oa
    case ng_transpose
    case vowel_transpose

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .ao_oa: return "hoa → hao（-ao / -iao 误打成 -oa）"
        case .ng_transpose: return "dagn / dnag → dang（-ang/-eng/-ing/-ong 顺序打反）"
        case .vowel_transpose: return "shiu → shui / jei → jie（双元音与翘舌顺序颠倒）"
        }
    }

    public var exampleText: String {
        switch self {
        case .ao_oa: return "雾凇默认开启：输入 hoa 自动纠正出「好」"
        case .ng_transpose: return "雾凇默认开启：输入 dagn 出「当」、xign 出「行」"
        case .vowel_transpose: return "雾凇默认开启：支持 -ui/-iu、-ei/-ie、-uan/-aun、hzi→zhi 纠错"
        }
    }

    public var schemaRules: [String] {
        switch self {
        case .ao_oa:
            return [
                "derive/([rtypsdghklzcbnm])ao$/$1oa/",
                "derive/([qtpdjlxbnm])iao$/$1ioa/",
                "derive/([qtpdjlxbnm])iao$/$1oia/"
            ]
        case .ng_transpose:
            return [
                "derive/([wrtypsdfghklzcbnm])ang$/$1nag/",
                "derive/([wrtypsdfghklzcbnm])ang$/$1agn/",
                "derive/([wrtpsdfghklzcbnm])eng$/$1neg/",
                "derive/([wrtpsdfghklzcbnm])eng$/$1egn/",
                "derive/([qtypdjlxbnm])ing$/$1nig/",
                "derive/([qtypdjlxbnm])ing$/$1ign/",
                "derive/([rtysdghklzcn])ong$/$1nog/",
                "derive/([rtysdghklzcn])ong$/$1ogn/",
                "derive/([qjlxn])iang$/$1aing/",
                "derive/([qjlxn])iang$/$1inag/",
                "derive/([g|h|k|zh|ch|sh])uang$/$1aung/",
                "derive/([g|h|k|zh|ch|sh])uang$/$1uagn/",
                "derive/([g|h|k|zh|ch|sh])uang$/$1unag/",
                "derive/([g|h|k|zh|ch|sh])uang$/$1augn/",
                "derive/([jqx])iong$/$1inog/",
                "derive/([jqx])iong$/$1oing/",
                "derive/([jqx])iong$/$1iogn/",
                "derive/([jqx])iong$/$1oign/"
            ]
        case .vowel_transpose:
            return [
                "derive/([zcs])h(a|e|i|u|ai|ei|an|en|ou|uo|ua|un|ui|uan|uai|uang|ang|eng|ong)$/h$1$2/",
                "derive/([zcs])h([aeiu])$/$1$2h/",
                "derive/^([wghk])ai$/$1ia/",
                "derive/([wfghkz])ei$/$1ie/",
                "derive/([jqx])ie$/$1ei/",
                "derive/([ypfm])ou$/$1uo/",
                "derive/([rtsghkzc])ui$/$1iu/",
                "derive/([qjlxnm])iu$/$1ui/",
                "derive/([g|k|h|zh|sh])ua$/$1au/",
                "derive/([g|h|k|zh|ch|sh])uai$/$1aui/",
                "derive/([qrtysdghjklzxcn])uan$/$1aun/",
                "derive/([nlyjqx])ue$/$1eu/"
            ]
        }
    }
}

public enum ExtendedTypoGroup: String, CaseIterable, Identifiable, Codable, Sendable {
    case ian_ain
    case an_na
    case en_ne_in_ni
    case ia_ai_un_nu

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .ian_ain: return "tain → tian（-ian 误打成 -ain）"
        case .an_na: return "dna → dan（-an 误打成 -na）"
        case .en_ne_in_ni: return "rne → ren & qni → qin（-en/-in 误打成 -ne/-ni）"
        case .ia_ai_un_nu: return "qai → qia & qnu → qun（-ia/-un 误打成 -ai/-nu）"
        }
    }

    public var exampleText: String {
        switch self {
        case .ian_ain: return "进阶容错：快打时输入 tain 自动出「天」"
        case .an_na: return "进阶容错：快打时输入 dna 自动出「但」"
        case .en_ne_in_ni: return "进阶容错：输入 rne 出「人」、qni 出「亲」"
        case .ia_ai_un_nu: return "进阶容错：输入 qai 出「恰」、qnu 出「群」（简拼混输偶有重码）"
        }
    }

    public var algebraRules: [String] {
        switch self {
        case .ian_ain:
            return ["derive/([qtpdjlxbnm])ian$/$1ain/"]
        case .an_na:
            return ["derive/([wrtypsdfghklzcbnm])an$/$1na/"]
        case .en_ne_in_ni:
            return [
                "derive/([wrpsdfghklzcbnm])en$/$1ne/",
                "derive/([qypjlxbnm])in$/$1ni/"
            ]
        case .ia_ai_un_nu:
            return [
                "derive/([qjx])ia$/$1ai/",
                "derive/([qrtysdghjklzxc])un$/$1nu/"
            ]
        }
    }
}

public enum RimeIceBaseAlgebra {
    /// All rules managed by SquirrelMate inside `speller/algebra/+` so we can update idempotently while keeping custom user rules.
    public static let allManagedPatchRules: Set<String> = {
        var set = Set<String>()
        for g in FuzzyPinyinGroup.allCases {
            set.formUnion(g.algebraRules)
        }
        for g in ExtendedTypoGroup.allCases {
            set.formUnion(g.algebraRules)
        }
        set.insert(FuzzyPinyinGroup.initialAbbrevCompletionRule)
        return set
    }()

    /// Built-in fallback matching `rime_ice.schema.yaml` `speller/algebra` when schema file isn't present on disk.
    public static let fallbackBaseRules: [String] = [
        "erase/^hm$/",
        "erase/^m$/",
        "erase/^n$/",
        "erase/^ng$/",
        "abbrev/^([a-z]).+$/$1/",
        "abbrev/^([zcs]h).+$/$1/",
        "derive/^([nl])ve$/$1ue/",
        "derive/^([jqxy])u/$1v/",
        "derive/^([nl])ue$/$1ve/",
        "derive/^([jqxy])v/$1u/"
    ]
    + BuiltInTypoGroup.vowel_transpose.schemaRules
    + BuiltInTypoGroup.ao_oa.schemaRules
    + BuiltInTypoGroup.ng_transpose.schemaRules
    + [
        "derive/([rtsdghkzc])o(u|ng)$/$1o/",
        "derive/(.+)ong$/$1on/",
        "derive/([tl])eng$/$1en/",
        "derive/([qwrtypsdfghjklzxcbnm])([aeio])ng$/$1ng/"
    ]
}
