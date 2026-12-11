import Foundation

public enum RimeConfigManager {
    public static let defaultSquirrelAppPath = "/Library/Input Methods/Squirrel.app"
    public static let wanxiangGramFileName = "wanxiang-lts-zh-hans.gram"

    // MARK: - Environment Health Diagnosis

    public static func diagnoseEnvironment(
        rimeDir: URL,
        isSandbox: Bool,
        squirrelAppPath: String = defaultSquirrelAppPath
    ) -> EnvironmentDiagnosis {
        let fm = FileManager.default
        let squirrelExists = fm.fileExists(atPath: squirrelAppPath)
        var squirrelVer: String? = nil
        if squirrelExists {
            let plistURL = URL(fileURLWithPath: squirrelAppPath).appendingPathComponent("Contents/Info.plist")
            if let dict = NSDictionary(contentsOf: plistURL) {
                squirrelVer = dict["CFBundleShortVersionString"] as? String
            }
        }

        var isDir: ObjCBool = false
        let rimeDirExists = fm.fileExists(atPath: rimeDir.path, isDirectory: &isDir) && isDir.boolValue

        let rimeIceURL = rimeDir.appendingPathComponent("rime_ice.schema.yaml")
        let rimeIceExists = fm.fileExists(atPath: rimeIceURL.path)
        var rimeIceVer: String? = nil
        if rimeIceExists, let content = try? String(contentsOf: rimeIceURL, encoding: .utf8) {
            let parsed = RimeYAML.parse(content)
            rimeIceVer = parsed.resolvePath("schema/version")?.stringValue
        }

        let rimeFrostExists = fm.fileExists(atPath: rimeDir.appendingPathComponent("rime_frost.schema.yaml").path)
            || fm.fileExists(atPath: rimeDir.appendingPathComponent("cn_dicts_d").path)
        let lufsExists = fm.fileExists(atPath: rimeDir.appendingPathComponent("lufs_pinyin.schema.yaml").path)

        let detectedDictName: String? = {
            if rimeFrostExists { return "白霜拼音" }
            if rimeIceExists { return "雾凇拼音" }
            if lufsExists { return "Lufs 方案" }
            if rimeDirExists,
               let files = try? fm.contentsOfDirectory(atPath: rimeDir.path),
               files.contains(where: { $0.hasSuffix(".schema.yaml") }) {
                return "自定义词库"
            }
            return nil
        }()

        let detectedDictVersion: String? = {
            if rimeFrostExists {
                return DictionaryVersionService.detectLocalVersion(for: .rimeFrost, in: rimeDir)
            }
            if rimeIceExists {
                return DictionaryVersionService.detectLocalVersion(for: .rimeIce, in: rimeDir)
            }
            if detectedDictName != nil {
                return DictionaryVersionService.detectLocalVersion(for: .customZip, in: rimeDir)
            }
            return nil
        }()

        let gramURL = rimeDir.appendingPathComponent(wanxiangGramFileName)
        var gramExists = false
        var gramSize: Int64 = 0
        if fm.fileExists(atPath: gramURL.path),
           let attrs = try? fm.attributesOfItem(atPath: gramURL.path),
           let size = attrs[.size] as? NSNumber {
            gramSize = size.int64Value
            gramExists = gramSize > 0
        }

        return EnvironmentDiagnosis(
            squirrelAppPath: squirrelAppPath,
            squirrelInstalled: squirrelExists,
            squirrelVersion: squirrelVer,
            rimeDirectory: rimeDir,
            rimeDirectoryExists: rimeDirExists,
            isSandboxMode: isSandbox,
            rimeIceInstalled: rimeIceExists,
            rimeIceVersion: rimeIceVer,
            rimeFrostInstalled: rimeFrostExists,
            installedDictName: detectedDictName,
            installedDictVersion: detectedDictVersion,
            wanxiangGramInstalled: gramExists,
            wanxiangGramSizeBytes: gramSize
        )
    }

    // MARK: - Loading Configuration from Disk

    public static func loadConfig(from rimeDir: URL) -> RimeConfigState {
        let fm = FileManager.default

        func readYAML(_ fileName: String) -> YAMLNode? {
            let url = rimeDir.appendingPathComponent(fileName)
            guard fm.fileExists(atPath: url.path),
                  let text = try? String(contentsOf: url, encoding: .utf8) else {
                return nil
            }
            return RimeYAML.parse(text)
        }

        var state = RimeConfigState()

        // 1. Read default.yaml & default.custom.yaml
        let defaultBase = readYAML("default.yaml")
        let defaultCustom = readYAML("default.custom.yaml")
        if let defaultCustom {
            state.rawDefaultCustom = defaultCustom
        }
        let defaultPatch = defaultCustom?.mapValue?["patch"]

        // Resolve schema_list
        if let customSchemas = extractSchemaList(from: defaultPatch?.resolvePath("schema_list")), !customSchemas.isEmpty {
            state.primarySchemaID = customSchemas[0]
            state.secondarySchemaIDs = Array(customSchemas.dropFirst())
        } else if let baseSchemas = extractSchemaList(from: defaultBase?.resolvePath("schema_list")), !baseSchemas.isEmpty {
            state.primarySchemaID = baseSchemas[0]
            state.secondarySchemaIDs = []
        } else {
            let rimeIceExists = fm.fileExists(atPath: rimeDir.appendingPathComponent("rime_ice.schema.yaml").path)
                || fm.fileExists(atPath: rimeDir.appendingPathComponent("rime_ice.custom.yaml").path)
            state.primarySchemaID = rimeIceExists ? "rime_ice" : "luna_pinyin_simp"
            state.secondarySchemaIDs = []
        }

        // Resolve menu/page_size
        if let ps = defaultPatch?.resolvePath("menu/page_size")?.intValue {
            state.pageSize = min(max(ps, 4), 9)
        } else if let ps = defaultBase?.resolvePath("menu/page_size")?.intValue {
            state.pageSize = min(max(ps, 4), 9)
        }

        // Resolve Shift_L switch behavior
        if let shiftRaw = defaultPatch?.resolvePath("ascii_composer/switch_key/Shift_L")?.stringValue,
           let behavior = ShiftSwitchBehavior(rawValue: shiftRaw) {
            state.leftShiftBehavior = behavior
        } else if let shiftRaw = defaultBase?.resolvePath("ascii_composer/switch_key/Shift_L")?.stringValue,
                  let behavior = ShiftSwitchBehavior(rawValue: shiftRaw) {
            state.leftShiftBehavior = behavior
        }

        // Resolve comma/period paging
        if let bindingsNode = defaultPatch?.resolvePath("key_binder/bindings/+")?.arrayValue {
            let hasComma = bindingsNode.contains(where: { isPagingBinding($0, accept: "comma") })
            let hasPeriod = bindingsNode.contains(where: { isPagingBinding($0, accept: "period") })
            state.enableCommaPeriodPaging = hasComma && hasPeriod
        }

        // 2. Read squirrel.yaml & squirrel.custom.yaml
        let squirrelBase = readYAML("squirrel.yaml")
        let squirrelCustom = readYAML("squirrel.custom.yaml")
        if let squirrelCustom {
            state.rawSquirrelCustom = squirrelCustom
        }
        let squirrelPatch = squirrelCustom?.mapValue?["patch"]

        // Merge preset_color_schemes from squirrel.yaml and squirrel.custom.yaml
        var mergedSchemes = ThemePresets.allBuiltInSchemes
        if let baseSchemesMap = squirrelBase?.resolvePath("preset_color_schemes")?.mapValue {
            for entry in baseSchemesMap.entries {
                if let m = entry.value.mapValue {
                    mergedSchemes[entry.key] = RimeColorScheme.fromYAMLMap(
                        id: entry.key,
                        map: m,
                        fallback: mergedSchemes[entry.key]
                    )
                }
            }
        }
        if let patchMap = squirrelPatch?.mapValue {
            // Check both `preset_color_schemes/<id>` slash-keys and nested `preset_color_schemes`
            for entry in patchMap.entries {
                if entry.key.hasPrefix("preset_color_schemes/") {
                    let parts = entry.key.dropFirst("preset_color_schemes/".count).split(separator: "/")
                    if parts.count == 1, let m = entry.value.mapValue {
                        let id = String(parts[0])
                        mergedSchemes[id] = RimeColorScheme.fromYAMLMap(
                            id: id,
                            map: m,
                            fallback: mergedSchemes[id]
                        )
                    }
                } else if entry.key == "preset_color_schemes", let nested = entry.value.mapValue {
                    for sub in nested.entries {
                        if let m = sub.value.mapValue {
                            mergedSchemes[sub.key] = RimeColorScheme.fromYAMLMap(
                                id: sub.key,
                                map: m,
                                fallback: mergedSchemes[sub.key]
                            )
                        }
                    }
                }
            }
        }
        state.schemes = mergedSchemes

        // Resolve active light & dark scheme IDs
        if let lightID = squirrelPatch?.resolvePath("style/color_scheme")?.stringValue {
            state.lightSchemeID = lightID
        } else if let lightID = squirrelBase?.resolvePath("style/color_scheme")?.stringValue {
            state.lightSchemeID = lightID
        }
        if let darkID = squirrelPatch?.resolvePath("style/color_scheme_dark")?.stringValue {
            state.darkSchemeID = darkID
        } else if let darkID = squirrelBase?.resolvePath("style/color_scheme_dark")?.stringValue {
            state.darkSchemeID = darkID
        } else {
            state.darkSchemeID = state.lightSchemeID
        }

        // Resolve Squirrel style properties honoring Squirrel's precedence:
        // active preset_color_schemes/<lightSchemeID> (in custom) > style/* (in custom) > active scheme > base style
        let customLightSchemeMap = squirrelPatch?.resolvePath("preset_color_schemes/\(state.lightSchemeID)")?.mapValue
        let activeScheme = state.schemes[state.lightSchemeID]

        if let ff = customLightSchemeMap?["font_face"]?.stringValue
            ?? squirrelPatch?.resolvePath("style/font_face")?.stringValue
            ?? activeScheme?.fontFace
            ?? squirrelBase?.resolvePath("style/font_face")?.stringValue {
            state.fontFace = ff
        }

        if let fp = customLightSchemeMap?["font_point"]?.doubleValue
            ?? squirrelPatch?.resolvePath("style/font_point")?.doubleValue
            ?? activeScheme?.fontPoint
            ?? squirrelBase?.resolvePath("style/font_point")?.doubleValue {
            state.fontPoint = min(max(fp, 12), 24)
        }

        if let lfp = customLightSchemeMap?["label_font_point"]?.doubleValue
            ?? squirrelPatch?.resolvePath("style/label_font_point")?.doubleValue
            ?? activeScheme?.labelFontPoint {
            state.labelFontPoint = min(max(lfp, 8), 18)
        }

        if let cfp = customLightSchemeMap?["comment_font_point"]?.doubleValue
            ?? squirrelPatch?.resolvePath("style/comment_font_point")?.doubleValue
            ?? activeScheme?.commentFontPoint {
            state.commentFontPoint = min(max(cfp, 10), 18)
        }

        if let layoutRaw = customLightSchemeMap?["candidate_list_layout"]?.stringValue
            ?? squirrelPatch?.resolvePath("style/candidate_list_layout")?.stringValue
            ?? activeScheme?.candidateListLayout?.rawValue
            ?? squirrelBase?.resolvePath("style/candidate_list_layout")?.stringValue,
           let layout = CandidateListLayout(rawValue: layoutRaw) {
            state.candidateLayout = layout
        }

        if let inlineVal = customLightSchemeMap?["inline_preedit"]?.boolValue
            ?? squirrelPatch?.resolvePath("style/inline_preedit")?.boolValue
            ?? activeScheme?.inlinePreedit
            ?? squirrelBase?.resolvePath("style/inline_preedit")?.boolValue {
            state.inlinePreedit = inlineVal
        }

        if let cr = customLightSchemeMap?["corner_radius"]?.doubleValue
            ?? squirrelPatch?.resolvePath("style/corner_radius")?.doubleValue
            ?? activeScheme.map(\.cornerRadius)
            ?? squirrelBase?.resolvePath("style/corner_radius")?.doubleValue {
            state.cornerRadius = min(max(cr, 0), 16)
        }

        if let hcr = customLightSchemeMap?["hilited_corner_radius"]?.doubleValue
            ?? squirrelPatch?.resolvePath("style/hilited_corner_radius")?.doubleValue
            ?? activeScheme.map(\.hilitedCornerRadius)
            ?? squirrelBase?.resolvePath("style/hilited_corner_radius")?.doubleValue {
            state.hilitedCornerRadius = min(max(hcr, 0), 16)
        }

        if let v = squirrelPatch?.resolvePath("style/translucency")?.boolValue
            ?? squirrelBase?.resolvePath("style/translucency")?.boolValue {
            state.translucency = v
        }
        if let v = squirrelPatch?.resolvePath("style/memorize_size")?.boolValue
            ?? squirrelBase?.resolvePath("style/memorize_size")?.boolValue {
            state.memorizeSize = v
        }
        if let v = squirrelPatch?.resolvePath("style/mutual_exclusive")?.boolValue
            ?? squirrelBase?.resolvePath("style/mutual_exclusive")?.boolValue {
            state.mutualExclusive = v
        }
        if let v = squirrelPatch?.resolvePath("style/show_paging")?.boolValue
            ?? squirrelBase?.resolvePath("style/show_paging")?.boolValue {
            state.showPaging = v
        }
        if let v = squirrelPatch?.resolvePath("style/line_spacing")?.intValue
            ?? squirrelBase?.resolvePath("style/line_spacing")?.intValue {
            state.lineSpacing = v
        }
        if let v = squirrelPatch?.resolvePath("style/spacing")?.intValue
            ?? squirrelBase?.resolvePath("style/spacing")?.intValue {
            state.spacing = v
        }
        if let v = squirrelPatch?.resolvePath("style/shadow_size")?.intValue
            ?? squirrelBase?.resolvePath("style/shadow_size")?.intValue {
            state.shadowSize = v
        }

        // Resolve app_options from squirrel.yaml & squirrel.custom.yaml
        var parsedApps: [String: PerAppOption] = [:]
        extractAppOptions(from: squirrelBase?.resolvePath("app_options"), into: &parsedApps)
        if let patchMap = squirrelPatch?.mapValue {
            for entry in patchMap.entries {
                if entry.key == "app_options" {
                    extractAppOptions(from: entry.value, into: &parsedApps)
                } else if entry.key.hasPrefix("app_options/") {
                    let tail = String(entry.key.dropFirst("app_options/".count))
                    let parts = tail.split(separator: "/").map(String.init)
                    if parts.count == 1, let subMap = entry.value.mapValue {
                        let bid = parts[0]
                        var opt = parsedApps[bid] ?? PerAppOption(bundleID: bid)
                        if let ascii = subMap["ascii_mode"]?.boolValue { opt.asciiMode = ascii }
                        if let noInl = subMap["no_inline"]?.boolValue { opt.noInline = noInl }
                        parsedApps[bid] = opt
                    } else if parts.count == 2 {
                        let bid = parts[0]
                        let field = parts[1]
                        var opt = parsedApps[bid] ?? PerAppOption(bundleID: bid)
                        if field == "ascii_mode", let b = entry.value.boolValue {
                            opt.asciiMode = b
                        } else if field == "no_inline", let b = entry.value.boolValue {
                            opt.noInline = b
                        }
                        parsedApps[bid] = opt
                    }
                }
            }
        }
        state.appOptions = parsedApps

        // 3. Read rime_ice.schema.yaml base speller/algebra
        if let rimeIceSchema = readYAML("rime_ice.schema.yaml"),
           let algArr = rimeIceSchema.resolvePath("speller/algebra")?.arrayValue {
            let rules = algArr.compactMap(\.stringValue)
            if !rules.isEmpty {
                state.baseRimeIceAlgebra = rules
            }
        }

        // 4. Read schema custom files (<primary>.custom.yaml & rime_ice.custom.yaml)
        var rawCustoms: [String: YAMLNode] = [:]
        let candidateSchemas = Set([state.primarySchemaID, "rime_ice"] + RimeSchemaCatalog.doublePinyinSchemas.map(\.id))
        for sid in candidateSchemas {
            if let node = readYAML("\(sid).custom.yaml") {
                rawCustoms[sid] = node
            }
        }
        state.rawSchemaCustoms = rawCustoms

        let activeSchemaPatch = rawCustoms[state.primarySchemaID]?.mapValue?["patch"]
            ?? rawCustoms["rime_ice"]?.mapValue?["patch"]

        if let lang = activeSchemaPatch?.resolvePath("grammar/language")?.stringValue,
           lang.contains("wanxiang") {
            state.enableWanxiangGrammar = true
        } else {
            state.enableWanxiangGrammar = false
        }

        if let preeditArr = activeSchemaPatch?.resolvePath("translator/preedit_format")?.arrayValue,
           preeditArr.isEmpty {
            state.keepRawDoublePinyinPreedit = true
        }

        // Parse fuzzy pinyin & typo correction from rime_ice.custom.yaml (or active schema custom)
        let algebraSourcePatch = rawCustoms["rime_ice"]?.mapValue?["patch"] ?? activeSchemaPatch
        if let plusNodes = algebraSourcePatch?.resolvePath("speller/algebra/+")?.arrayValue {
            let ruleSet = Set(plusNodes.compactMap(\.stringValue))
            state.enabledFuzzyGroups = detectFuzzyGroups(in: ruleSet)
            state.enabledExtendedTypoGroups = detectExtendedTypoGroups(in: ruleSet)
            state.enabledBuiltInTypoGroups = Set(BuiltInTypoGroup.allCases)
        } else if let fullNodes = algebraSourcePatch?.resolvePath("speller/algebra")?.arrayValue {
            let ruleSet = Set(fullNodes.compactMap(\.stringValue))
            state.enabledFuzzyGroups = detectFuzzyGroups(in: ruleSet)
            state.enabledExtendedTypoGroups = detectExtendedTypoGroups(in: ruleSet)
            var builtIns = Set<BuiltInTypoGroup>()
            for group in BuiltInTypoGroup.allCases {
                // Consider enabled if majority of its rules are present
                let matches = group.schemaRules.filter { ruleSet.contains($0) }.count
                if matches > group.schemaRules.count / 2 {
                    builtIns.insert(group)
                }
            }
            state.enabledBuiltInTypoGroups = builtIns
        }

        // Check double pinyin auxiliary sync (`melt_eng.custom.yaml`)
        if state.isPrimaryDoublePinyin,
           let meltNode = readYAML("melt_eng.custom.yaml"),
           let inc = meltNode.mapValue?["patch"]?.resolvePath("speller/algebra/__include")?.stringValue {
            state.syncDoublePinyinAuxSchemas = inc.contains("algebra_double_pinyin")
        }

        return state
    }

    // MARK: - Patch Generation (100% Lossless Merge)

    public static func generatePatches(for state: RimeConfigState) -> GeneratedPatchFiles {
        let defaultYAML = buildDefaultCustomYAML(state: state)
        let squirrelYAML = buildSquirrelCustomYAML(state: state)
        let activeSchemaYAML = buildActiveSchemaCustomYAML(state: state)
        let (meltYAML, radicalYAML) = buildDoublePinyinAuxYAMLs(state: state)

        return GeneratedPatchFiles(
            defaultCustomYAML: defaultYAML,
            squirrelCustomYAML: squirrelYAML,
            activeSchemaFileName: state.activeSchemaCustomFileName,
            activeSchemaCustomYAML: activeSchemaYAML,
            meltEngCustomYAML: meltYAML,
            radicalPinyinCustomYAML: radicalYAML
        )
    }

    /// Writes generated patch files into `rimeDir` atomically.
    public static func writePatches(_ patches: GeneratedPatchFiles, to rimeDir: URL) throws {
        let fm = FileManager.default
        if !fm.fileExists(atPath: rimeDir.path) {
            try fm.createDirectory(at: rimeDir, withIntermediateDirectories: true)
        }

        try patches.defaultCustomYAML.write(
            to: rimeDir.appendingPathComponent("default.custom.yaml"),
            atomically: true,
            encoding: .utf8
        )
        try patches.squirrelCustomYAML.write(
            to: rimeDir.appendingPathComponent("squirrel.custom.yaml"),
            atomically: true,
            encoding: .utf8
        )
        try patches.activeSchemaCustomYAML.write(
            to: rimeDir.appendingPathComponent(patches.activeSchemaFileName),
            atomically: true,
            encoding: .utf8
        )

        if let melt = patches.meltEngCustomYAML {
            try melt.write(
                to: rimeDir.appendingPathComponent("melt_eng.custom.yaml"),
                atomically: true,
                encoding: .utf8
            )
        }
        if let radical = patches.radicalPinyinCustomYAML {
            try radical.write(
                to: rimeDir.appendingPathComponent("radical_pinyin.custom.yaml"),
                atomically: true,
                encoding: .utf8
            )
        }
    }

    // MARK: - Individual File Builders

    private static func buildDefaultCustomYAML(state: RimeConfigState) -> String {
        var rootMap = state.rawDefaultCustom.mapValue ?? YAMLMap()
        var patchMap = rootMap["patch"]?.mapValue ?? YAMLMap()

        // 1. schema_list
        var orderedSchemas = [state.primarySchemaID]
        for sec in state.secondarySchemaIDs where sec != state.primarySchemaID && !orderedSchemas.contains(sec) {
            orderedSchemas.append(sec)
        }
        let schemaNodes: [YAMLNode] = orderedSchemas.map { sid in
            var m = YAMLMap()
            m["schema"] = .string(sid, style: .plain)
            return .map(m, flow: false)
        }
        patchMap["schema_list"] = .array(schemaNodes, flow: false)

        // 2. menu/page_size
        patchMap["menu/page_size"] = .int(min(max(state.pageSize, 4), 9))

        // 3. ascii_composer/switch_key/Shift_L
        patchMap["ascii_composer/switch_key/Shift_L"] = .string(state.leftShiftBehavior.rawValue, style: .plain)

        // 4. key_binder/bindings/+ (comma/period paging, preserving any custom user bindings!)
        let existingBindings = patchMap["key_binder/bindings/+"]?.arrayValue ?? []
        var preservedBindings = existingBindings.filter { node in
            !isPagingBinding(node, accept: "comma") && !isPagingBinding(node, accept: "period")
        }
        if state.enableCommaPeriodPaging {
            preservedBindings.append(makePagingBinding(accept: "comma", send: "Page_Up"))
            preservedBindings.append(makePagingBinding(accept: "period", send: "Page_Down"))
        }
        if preservedBindings.isEmpty {
            patchMap.removeValue(forKey: "key_binder/bindings/+")
        } else {
            patchMap["key_binder/bindings/+"] = .array(preservedBindings, flow: false)
        }

        rootMap["patch"] = .map(patchMap, flow: false)
        return RimeYAML.emit(.map(rootMap, flow: false), blankLineBetweenPatchGroups: true)
    }

    private static func buildSquirrelCustomYAML(state: RimeConfigState) -> String {
        var rootMap = state.rawSquirrelCustom.mapValue ?? YAMLMap()
        let oldPatchMap = rootMap["patch"]?.mapValue ?? YAMLMap()

        func numberNode(_ v: Double) -> YAMLNode {
            v.rounded() == v ? .int(Int(v)) : .double(v)
        }

        // Preserve non-managed keys from old patchMap
        let managedStyleKeys: Set<String> = [
            "style/color_scheme",
            "style/color_scheme_dark",
            "style/translucency",
            "style/memorize_size",
            "style/mutual_exclusive",
            "style/show_paging",
            "style/candidate_list_layout",
            "style/text_orientation",
            "style/inline_preedit",
            "style/corner_radius",
            "style/hilited_corner_radius",
            "style/line_spacing",
            "style/spacing",
            "style/shadow_size",
            "style/font_face",
            "style/font_point",
            "style/label_font_point",
            "style/comment_font_point"
        ]

        var patchMap = YAMLMap()

        // 1. Global style/* slash-path keys
        patchMap["style/color_scheme"] = .string(state.lightSchemeID, style: .plain)
        patchMap["style/color_scheme_dark"] = .string(state.darkSchemeID, style: .plain)
        patchMap["style/translucency"] = .bool(state.translucency)
        patchMap["style/memorize_size"] = .bool(state.memorizeSize)
        patchMap["style/mutual_exclusive"] = .bool(state.mutualExclusive)
        patchMap["style/show_paging"] = .bool(state.showPaging)
        patchMap["style/candidate_list_layout"] = .string(state.candidateLayout.rawValue, style: .plain)
        patchMap["style/text_orientation"] = .string("horizontal", style: .plain)
        patchMap["style/inline_preedit"] = .bool(state.inlinePreedit)
        patchMap["style/corner_radius"] = numberNode(state.cornerRadius)
        patchMap["style/hilited_corner_radius"] = numberNode(state.hilitedCornerRadius)
        patchMap["style/line_spacing"] = .int(state.lineSpacing)
        patchMap["style/spacing"] = .int(state.spacing)
        patchMap["style/shadow_size"] = .int(state.shadowSize)
        if let extraExp = oldPatchMap["style/surrounding_extra_expansion"] {
            patchMap["style/surrounding_extra_expansion"] = extraExp
        }
        patchMap["style/font_face"] = .string(state.fontFace, style: .double)
        patchMap["style/font_point"] = numberNode(state.fontPoint)
        patchMap["style/label_font_point"] = numberNode(state.labelFontPoint)
        patchMap["style/comment_font_point"] = numberNode(state.commentFontPoint)

        // Preserve any other user-written `style/*` slash-keys
        for entry in oldPatchMap.entries where entry.key.hasPrefix("style/") && !managedStyleKeys.contains(entry.key) {
            if !patchMap.contains(entry.key) {
                patchMap[entry.key] = entry.value
            }
        }

        // 2. Dual-Write Active Light & Dark Color Schemes (`preset_color_schemes/<id>`)
        let lightScheme = state.activeLightScheme
        patchMap["preset_color_schemes/\(state.lightSchemeID)"] = .map(
            lightScheme.toYAMLMap(
                syncedFontFace: state.fontFace,
                syncedFontPoint: state.fontPoint,
                syncedLabelFontPoint: state.labelFontPoint,
                syncedCommentFontPoint: state.commentFontPoint,
                syncedLayout: state.candidateLayout,
                syncedInlinePreedit: state.inlinePreedit,
                syncedCornerRadius: state.cornerRadius,
                syncedHilitedCornerRadius: state.hilitedCornerRadius
            ),
            flow: false
        )

        if state.darkSchemeID != state.lightSchemeID {
            let darkScheme = state.activeDarkScheme
            patchMap["preset_color_schemes/\(state.darkSchemeID)"] = .map(
                darkScheme.toYAMLMap(
                    syncedFontFace: state.fontFace,
                    syncedFontPoint: state.fontPoint,
                    syncedLabelFontPoint: state.labelFontPoint,
                    syncedCommentFontPoint: state.commentFontPoint,
                    syncedLayout: state.candidateLayout,
                    syncedInlinePreedit: state.inlinePreedit,
                    syncedCornerRadius: state.cornerRadius,
                    syncedHilitedCornerRadius: state.hilitedCornerRadius
                ),
                flow: false
            )
        }

        // Preserve any OTHER `preset_color_schemes/<other>` blocks the user previously had in `squirrel.custom.yaml`
        for entry in oldPatchMap.entries where entry.key.hasPrefix("preset_color_schemes/") {
            if !patchMap.contains(entry.key) {
                patchMap[entry.key] = entry.value
            }
        }

        // 3. Per-App Auto-English (`app_options/<bundle_id>/ascii_mode` & `no_inline`)
        let sortedApps = state.appOptions.values.sorted { $0.bundleID < $1.bundleID }
        for app in sortedApps {
            if app.asciiMode {
                patchMap["app_options/\(app.bundleID)/ascii_mode"] = .bool(true)
            }
            if app.noInline {
                patchMap["app_options/\(app.bundleID)/no_inline"] = .bool(true)
            }
        }

        // Preserve unmanaged app_options slash keys (e.g. `app_options/com.google.Chrome/inline: true`)
        for entry in oldPatchMap.entries where entry.key.hasPrefix("app_options/") {
            let tail = String(entry.key.dropFirst("app_options/".count))
            let parts = tail.split(separator: "/").map(String.init)
            if parts.count == 2 && (parts[1] == "ascii_mode" || parts[1] == "no_inline") {
                continue // Managed above
            }
            if parts.count == 1, let subMap = entry.value.mapValue {
                // Keep non-managed fields inside nested `app_options/<bundle_id>: { inline: true }`
                var filtered = subMap
                filtered.removeValue(forKey: "ascii_mode")
                filtered.removeValue(forKey: "no_inline")
                if !filtered.isEmpty {
                    for fEntry in filtered.entries {
                        patchMap["app_options/\(parts[0])/\(fEntry.key)"] = fEntry.value
                    }
                }
                continue
            }
            if !patchMap.contains(entry.key) {
                patchMap[entry.key] = entry.value
            }
        }

        // 4. Preserve any completely unknown user keys in `patch:`
        for entry in oldPatchMap.entries {
            if entry.key.hasPrefix("style/")
                || entry.key.hasPrefix("preset_color_schemes/")
                || entry.key.hasPrefix("app_options/")
                || entry.key == "app_options" {
                continue
            }
            if !patchMap.contains(entry.key) {
                patchMap[entry.key] = entry.value
            }
        }

        rootMap["patch"] = .map(patchMap, flow: false)
        return RimeYAML.emit(.map(rootMap, flow: false), blankLineBetweenPatchGroups: true)
    }

    private static func buildActiveSchemaCustomYAML(state: RimeConfigState) -> String {
        let schemaID = state.primarySchemaID
        var rootMap = state.rawSchemaCustoms[schemaID]?.mapValue ?? YAMLMap()
        var patchMap = rootMap["patch"]?.mapValue ?? YAMLMap()

        // 1. Wanxiang Offline Grammar Model block
        if state.enableWanxiangGrammar {
            // Preserve user's custom numeric tweaks if `grammar` map already exists
            var grammarMap = patchMap["grammar"]?.mapValue ?? YAMLMap()
            grammarMap["language"] = .string("wanxiang-lts-zh-hans", style: .plain)
            if grammarMap["collocation_max_length"] == nil { grammarMap["collocation_max_length"] = .int(5) }
            if grammarMap["collocation_min_length"] == nil { grammarMap["collocation_min_length"] = .int(2) }
            if grammarMap["collocation_penalty"] == nil { grammarMap["collocation_penalty"] = .int(-12) }
            if grammarMap["non_collocation_penalty"] == nil { grammarMap["non_collocation_penalty"] = .int(-12) }
            if grammarMap["weak_collocation_penalty"] == nil { grammarMap["weak_collocation_penalty"] = .int(-24) }
            if grammarMap["rear_penalty"] == nil { grammarMap["rear_penalty"] = .int(-18) }
            patchMap["grammar"] = .map(grammarMap, flow: false)

            patchMap["translator/contextual_suggestions"] = .bool(true)
            if patchMap["translator/max_homophones"] == nil { patchMap["translator/max_homophones"] = .int(7) }
            if patchMap["translator/max_homographs"] == nil { patchMap["translator/max_homographs"] = .int(7) }
        } else {
            patchMap.removeValue(forKey: "grammar")
            patchMap.removeKeys { $0.hasPrefix("grammar/") }
            patchMap.removeValue(forKey: "translator/contextual_suggestions")
            patchMap.removeValue(forKey: "translator/max_homophones")
            patchMap.removeValue(forKey: "translator/max_homographs")
        }

        // 2. Double pinyin raw preedit option
        if state.isPrimaryDoublePinyin {
            if state.keepRawDoublePinyinPreedit {
                patchMap["translator/preedit_format"] = .array([], flow: true)
            } else {
                patchMap.removeValue(forKey: "translator/preedit_format")
            }
        }

        // 3. Fuzzy Pinyin & Typo Auto-Correction (`speller/algebra/+` or `speller/algebra`)
        // Applies to Full Pinyin (`rime_ice` / `luna_pinyin*`)
        if !state.isPrimaryDoublePinyin {
            var newManagedRules: [String] = []
            for group in FuzzyPinyinGroup.allCases where state.enabledFuzzyGroups.contains(group) {
                newManagedRules.append(contentsOf: group.algebraRules)
            }
            for group in ExtendedTypoGroup.allCases where state.enabledExtendedTypoGroups.contains(group) {
                newManagedRules.append(contentsOf: group.algebraRules)
            }
            let hasAnyInitialFuzzy = state.enabledFuzzyGroups.contains(where: \.isInitialConsonant)
            if hasAnyInitialFuzzy {
                newManagedRules.append(FuzzyPinyinGroup.initialAbbrevCompletionRule)
            }

            let allBuiltInsEnabled = (state.enabledBuiltInTypoGroups.count == BuiltInTypoGroup.allCases.count)

            if allBuiltInsEnabled {
                // Clean `speller/algebra/+` mode (non-destructive to future rime-ice updates!)
                patchMap.removeValue(forKey: "speller/algebra")

                let existingPlus = patchMap["speller/algebra/+"]?.arrayValue?.compactMap(\.stringValue) ?? []
                let preservedCustomRules = existingPlus.filter { !RimeIceBaseAlgebra.allManagedPatchRules.contains($0) }

                var combined: [String] = []
                var seen = Set<String>()
                for r in preservedCustomRules + newManagedRules {
                    if !seen.contains(r) {
                        seen.insert(r)
                        combined.append(r)
                    }
                }

                if combined.isEmpty {
                    patchMap.removeValue(forKey: "speller/algebra/+")
                } else {
                    patchMap["speller/algebra/+"] = .array(
                        combined.map { .string($0, style: .plain) },
                        flow: false
                    )
                }
            } else {
                // User explicitly disabled at least one built-in rime-ice typo group -> filter base rules
                patchMap.removeValue(forKey: "speller/algebra/+")
                var disabledRules = Set<String>()
                for group in BuiltInTypoGroup.allCases where !state.enabledBuiltInTypoGroups.contains(group) {
                    disabledRules.formUnion(group.schemaRules)
                }

                var fullRules = state.baseRimeIceAlgebra.filter { !disabledRules.contains($0) }
                var seen = Set(fullRules)
                for r in newManagedRules where !seen.contains(r) {
                    seen.insert(r)
                    fullRules.append(r)
                }

                patchMap["speller/algebra"] = .array(
                    fullRules.map { .string($0, style: .plain) },
                    flow: false
                )
            }
        }

        rootMap["patch"] = .map(patchMap, flow: false)
        return RimeYAML.emit(.map(rootMap, flow: false), blankLineBetweenPatchGroups: true)
    }

    private static func buildDoublePinyinAuxYAMLs(state: RimeConfigState) -> (meltEng: String?, radicalPinyin: String?) {
        let desc = RimeSchemaCatalog.descriptor(for: state.primarySchemaID)
        guard desc.isDoublePinyin,
              state.syncDoublePinyinAuxSchemas,
              let anchor = desc.rimeIceAlgebraAnchor else {
            return (nil, nil)
        }

        func makeIncludePatch(schemaFile: String) -> String {
            var incMap = YAMLMap()
            incMap["__include"] = .string("\(schemaFile):/\(anchor)", style: .plain)
            var patchMap = YAMLMap()
            patchMap["speller/algebra"] = .map(incMap, flow: false)
            var root = YAMLMap()
            root["patch"] = .map(patchMap, flow: false)
            return RimeYAML.emit(.map(root, flow: false))
        }

        return (
            makeIncludePatch(schemaFile: "melt_eng.schema.yaml"),
            makeIncludePatch(schemaFile: "radical_pinyin.schema.yaml")
        )
    }

    // MARK: - Helpers

    private static func extractSchemaList(from node: YAMLNode?) -> [String]? {
        guard let arr = node?.arrayValue else { return nil }
        var ids: [String] = []
        for item in arr {
            if let sid = item.mapValue?["schema"]?.stringValue, !sid.isEmpty {
                ids.append(sid)
            } else if let sid = item.stringValue, !sid.isEmpty {
                ids.append(sid)
            }
        }
        return ids.isEmpty ? nil : ids
    }

    private static func isPagingBinding(_ node: YAMLNode, accept: String) -> Bool {
        guard let m = node.mapValue else { return false }
        return m["accept"]?.stringValue == accept && m["when"]?.stringValue == "has_menu"
    }

    private static func makePagingBinding(accept: String, send: String) -> YAMLNode {
        var m = YAMLMap()
        m["when"] = .string("has_menu", style: .plain)
        m["accept"] = .string(accept, style: .plain)
        m["send"] = .string(send, style: .plain)
        return .map(m, flow: true)
    }

    private static func extractAppOptions(from node: YAMLNode?, into dict: inout [String: PerAppOption]) {
        guard let map = node?.mapValue else { return }
        for entry in map.entries {
            guard let sub = entry.value.mapValue else { continue }
            var opt = dict[entry.key] ?? PerAppOption(bundleID: entry.key)
            if let ascii = sub["ascii_mode"]?.boolValue { opt.asciiMode = ascii }
            if let noInl = sub["no_inline"]?.boolValue { opt.noInline = noInl }
            dict[entry.key] = opt
        }
    }

    private static func detectFuzzyGroups(in ruleSet: Set<String>) -> Set<FuzzyPinyinGroup> {
        var result = Set<FuzzyPinyinGroup>()
        for group in FuzzyPinyinGroup.allCases {
            if group.algebraRules.allSatisfy({ ruleSet.contains($0) }) {
                result.insert(group)
            }
        }
        return result
    }

    private static func detectExtendedTypoGroups(in ruleSet: Set<String>) -> Set<ExtendedTypoGroup> {
        var result = Set<ExtendedTypoGroup>()
        for group in ExtendedTypoGroup.allCases {
            if group.algebraRules.allSatisfy({ ruleSet.contains($0) }) {
                result.insert(group)
            }
        }
        return result
    }
}
