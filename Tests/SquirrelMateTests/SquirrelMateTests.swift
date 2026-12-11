import Foundation
import Testing
@testable import SquirrelMateCore

@Suite("SquirrelMate Core Test Suite")
struct SquirrelMateTests {

    private func makeTempDir(prefix: String = "SquirrelMateTest") throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("\(prefix)-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    // MARK: - 1. All 9 ABGR Color Test Vectors (PRD Section 3.2.3)

    @Test("ABGR Vector 1: WeChat Light Green 0x7BAE4F -> (79, 174, 123, 255)")
    func wechatLightGreenABGR() throws {
        let c = try #require(RimeColor(rimeHex: "0x7BAE4F"))
        #expect(c == RimeColor(r: 79, g: 174, b: 123, a: 255))
        #expect(c.rimeHexString == "0x7BAE4F")
        #expect(c.cssHexString == "#4FAE7B")
    }

    @Test("ABGR Vector 2: WeChat Dark Green 0x74A54B -> (75, 165, 116, 255)")
    func wechatDarkGreenABGR() throws {
        let c = try #require(RimeColor(rimeHex: "0x74A54B"))
        #expect(c == RimeColor(r: 75, g: 165, b: 116, a: 255))
        #expect(c.rimeHexString == "0x74A54B")
        #expect(c.cssHexString == "#4BA574")
    }

    @Test("ABGR Vector 3: macOS 14 Light Blue 0xD05925 -> (37, 89, 208, 255)")
    func macos14BlueABGR() throws {
        let c = try #require(RimeColor(rimeHex: "0xD05925"))
        #expect(c == RimeColor(r: 37, g: 89, b: 208, a: 255))
        #expect(c.rimeHexString == "0xD05925")
        #expect(c.cssHexString == "#2559D0")
    }

    @Test("ABGR Vector 4 & 5: Apathy Blue Text 0xEE6E00 & Light Blue Back 0xFFF0E4")
    func apathyColorsABGR() throws {
        let text = try #require(RimeColor(rimeHex: "0xEE6E00"))
        #expect(text == RimeColor(r: 0, g: 110, b: 238, a: 255))
        #expect(text.cssHexString == "#006EEE")

        let back = try #require(RimeColor(rimeHex: "0xFFF0E4"))
        #expect(back == RimeColor(r: 228, g: 240, b: 255, a: 255))
        #expect(back.cssHexString == "#E4F0FF")
    }

    @Test("ABGR Vector 6: Ayaya Cherry Pink 0x7A40EC -> (236, 64, 122, 255)")
    func ayayaPinkABGR() throws {
        let c = try #require(RimeColor(rimeHex: "0x7A40EC"))
        #expect(c == RimeColor(r: 236, g: 64, b: 122, a: 255))
        #expect(c.rimeHexString == "0x7A40EC")
        #expect(c.cssHexString == "#EC407A")
    }

    @Test("ABGR Vector 7: Semi-transparent Black 0xD8000000 -> (0, 0, 0, 216)")
    func semiTransparentBlackABGR() throws {
        let c = try #require(RimeColor(rimeHex: "0xD8000000"))
        #expect(c == RimeColor(r: 0, g: 0, b: 0, a: 216))
        #expect(c.rimeHexString == "0xD8000000")
    }

    @Test("ABGR Vector 8 & 9: Critical Zero Trap 0x000000 (Opaque Black) vs 0x00000000 (Fully Transparent)")
    func opaqueBlackVsTransparentZeroTrap() throws {
        let opaque = try #require(RimeColor(rimeHex: "0x000000"))
        let transparent = try #require(RimeColor(rimeHex: "0x00000000"))

        #expect(opaque == RimeColor(r: 0, g: 0, b: 0, a: 255))
        #expect(transparent == RimeColor(r: 0, g: 0, b: 0, a: 0))
        #expect(opaque != transparent)
        #expect(opaque.rimeHexString == "0x000000")
        #expect(transparent.rimeHexString == "0x00000000")
    }

    @Test("ABGR YAML AST preserves 6-digit 0x000000 vs 8-digit 0x00000000 without collapsing to integer 0")
    func yamlHexZeroTrapPreservation() {
        let yaml = """
        patch:
          opaque_black: 0x000000
          full_transparent: 0x00000000
          lowercase_green: 0x7bae4f
        """
        let parsed = RimeYAML.parse(yaml)
        #expect(parsed.resolvePath("patch/opaque_black")?.rimeColorValue == RimeColor(r: 0, g: 0, b: 0, a: 255))
        #expect(parsed.resolvePath("patch/full_transparent")?.rimeColorValue == RimeColor(r: 0, g: 0, b: 0, a: 0))
        #expect(parsed.resolvePath("patch/lowercase_green")?.rimeColorValue == RimeColor(r: 79, g: 174, b: 123, a: 255))

        let emitted = RimeYAML.emit(parsed)
        #expect(emitted.contains("opaque_black: 0x000000\n"))
        #expect(emitted.contains("full_transparent: 0x00000000\n"))
    }

    @Test("Invalid Rime hex strings are rejected cleanly")
    func invalidRimeHexRejected() {
        #expect(RimeColor(rimeHex: "#7BAE4F") == nil)
        #expect(RimeColor(rimeHex: "7BAE4F") == nil)
        #expect(RimeColor(rimeHex: "0x") == nil)
        #expect(RimeColor(rimeHex: "0x123456789") == nil)
        #expect(RimeColor(rimeHex: "0xZZZZZZ") == nil)
    }

    @Test("NSColor <-> RimeColor round-trip conversion")
    func nsColorConversionRoundTrip() {
        let original = RimeColor(r: 79, g: 174, b: 123, a: 216)
        let nsCol = original.nsColor(colorSpace: .displayP3)
        let roundTripped = RimeColor(nsColor: nsCol, colorSpace: .displayP3)
        #expect(abs(Int(roundTripped.r) - Int(original.r)) <= 1)
        #expect(abs(Int(roundTripped.g) - Int(original.g)) <= 1)
        #expect(abs(Int(roundTripped.b) - Int(original.b)) <= 1)
        #expect(abs(Int(roundTripped.a) - Int(original.a)) <= 1)
    }

    // MARK: - 2. YAML Parser & Emitter Edge Cases

    @Test("YAML parser handles comments, unicode escapes \\u2005, empty strings, flow maps, multiline arrays, and block scalars")
    func yamlEdgeCasesAndUnicodeEscapes() {
        let yaml = #"""
        # Header comment
        patch:
          author: "Lufs X <i@isteed.cc>" # inline comment after email
          candidate_format: "[label]\u2005[candidate] [comment]"
          empty_font: ""
          key_binder/bindings/+:
            - { when: has_menu, accept: comma, send: Page_Up }
          words: [
            aid, ann,
            bail # comment inside multiline flow array
          ]
          description: |
            雾凇拼音
            https://github.com/iDvel/rime-ice
        """#

        let parsed = RimeYAML.parse(yaml)
        #expect(parsed.resolvePath("patch/author")?.stringValue == "Lufs X <i@isteed.cc>")
        #expect(parsed.resolvePath("patch/candidate_format")?.stringValue == "[label]\u{2005}[candidate] [comment]")
        #expect(parsed.resolvePath("patch/empty_font")?.stringValue == "")
        #expect(parsed.resolvePath("patch/words")?.arrayValue?.count == 3)
        #expect(parsed.resolvePath("patch/description")?.stringValue?.contains("https://github.com/iDvel/rime-ice") == true)

        let emitted = RimeYAML.emit(parsed)
        #expect(emitted.contains(#""[label]\u2005[candidate] [comment]""#))
        #expect(emitted.contains(#"empty_font: """#))
        #expect(emitted.contains("- { when: has_menu, accept: comma, send: Page_Up }"))
    }

    // MARK: - 3. Real-World Fixture Loading & Full Round-Trip Modification

    @Test("Real-world user fixture loads 100% accurately and survives full multi-panel round-trip modification")
    func realWorldUserFixtureLoadingAndRoundTrip() throws {
        let tempDir = try makeTempDir(prefix: "RealWorldFixture")
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let realDefaultCustom = """
        patch:
          menu/page_size: 7
        """

        let realSquirrelCustom = #"""
        patch:
          style/color_scheme: wechat
          style/color_scheme_dark: wechat_dark
          style/translucency: true
          style/memorize_size: false
          style/mutual_exclusive: true
          style/show_paging: false
          style/line_spacing: 5
          style/spacing: 8
          style/shadow_size: 0
          style/surrounding_extra_expansion: 0

          preset_color_schemes/wechat:
            name: "高仿微信输入法"
            author: "Lufs X <i@isteed.cc>"
            font_face: "LXGWWenKai-Regular, PingFangSC-Regular"
            font_point: 16
            label_font_face: "LXGWWenKai-Regular, PingFangSC-Regular"
            label_font_point: 12
            comment_font_face: "LXGWWenKai-Regular, PingFangSC-Regular"
            comment_font_point: 12
            candidate_format: "[label]\u2005[candidate] [comment]"
            candidate_list_layout: linear
            text_orientation: horizontal
            inline_preedit: true
            corner_radius: 7
            hilited_corner_radius: 7
            border_height: -2
            color_space: display_p3
            back_color: 0xFFFFFF
            border_color: 0xFFFFFF
            candidate_text_color: 0x444444
            comment_text_color: 0x8E8E8E
            label_color: 0x888785
            hilited_candidate_back_color: 0x7BAE4F
            hilited_candidate_text_color: 0xFFFFFF
            hilited_comment_text_color: 0xF0F0F0
            hilited_candidate_label_color: 0xFFFFFF
            text_color: 0xFFFFFF
            hilited_text_color: 0xD8000000

          preset_color_schemes/wechat_dark:
            name: "高仿暗色微信输入法"
            author: "Lufs X <i@isteed.cc>"
            font_face: "LXGWWenKai-Regular, PingFangSC-Regular"
            font_point: 16
            label_font_face: "LXGWWenKai-Regular, PingFangSC-Regular"
            label_font_point: 12
            comment_font_face: "LXGWWenKai-Regular, PingFangSC-Regular"
            comment_font_point: 12
            candidate_format: "[label]\u2005[candidate] [comment]"
            candidate_list_layout: linear
            text_orientation: horizontal
            inline_preedit: true
            corner_radius: 7
            hilited_corner_radius: 7
            border_height: -2
            color_space: display_p3
            back_color: 0x151515
            border_color: 0x151515
            candidate_text_color: 0xB9B9B9
            comment_text_color: 0x8E8E8E
            label_color: 0x888785
            hilited_candidate_back_color: 0x74A54B
            hilited_candidate_text_color: 0xFFFFFF
            hilited_comment_text_color: 0xF0F0F0
            hilited_candidate_label_color: 0xFFFFFF
            text_color: 0xFFFFFF
            hilited_text_color: 0x777777
        """#

        let realRimeIceCustom = """
        patch:
          grammar:
            language: wanxiang-lts-zh-hans
            collocation_max_length: 5
            collocation_min_length: 2
            collocation_penalty: -12
            non_collocation_penalty: -12
            weak_collocation_penalty: -24
            rear_penalty: -18
          translator/contextual_suggestions: true
          translator/max_homophones: 7
          translator/max_homographs: 7
        """

        let minimalRimeIceSchema = """
        schema:
          schema_id: rime_ice
          version: "2026-03-08"
        """

        try realDefaultCustom.write(to: tempDir.appendingPathComponent("default.custom.yaml"), atomically: true, encoding: .utf8)
        try realSquirrelCustom.write(to: tempDir.appendingPathComponent("squirrel.custom.yaml"), atomically: true, encoding: .utf8)
        try realRimeIceCustom.write(to: tempDir.appendingPathComponent("rime_ice.custom.yaml"), atomically: true, encoding: .utf8)
        try minimalRimeIceSchema.write(to: tempDir.appendingPathComponent("rime_ice.schema.yaml"), atomically: true, encoding: .utf8)

        var state = RimeConfigManager.loadConfig(from: tempDir)
        #expect(state.primarySchemaID == "rime_ice")
        #expect(state.pageSize == 7)
        #expect(state.lightSchemeID == "wechat")
        #expect(state.darkSchemeID == "wechat_dark")
        #expect(state.fontFace == "LXGWWenKai-Regular, PingFangSC-Regular")
        #expect(state.fontPoint == 16)
        #expect(state.labelFontPoint == 12)
        #expect(state.candidateLayout == .linear)
        #expect(state.inlinePreedit == true)
        #expect(state.memorizeSize == false)
        #expect(state.translucency == true)
        #expect(state.cornerRadius == 7)
        #expect(state.hilitedCornerRadius == 7)
        #expect(state.enableWanxiangGrammar == true)

        // Modify across all 4 settings domains
        state.pageSize = 9
        state.lightSchemeID = "macos14"
        state.darkSchemeID = "macos14_dark"
        state.fontFace = "PingFangSC-Regular"
        state.fontPoint = 18
        state.candidateLayout = .stacked
        state.cornerRadius = 11
        state.hilitedCornerRadius = 8
        state.enableCommaPeriodPaging = true
        state.enabledFuzzyGroups = [.zh_z, .an_ang]
        state.enabledExtendedTypoGroups = [.ian_ain]
        state.appOptions["com.apple.Terminal"] = PerAppOption(bundleID: "com.apple.Terminal", asciiMode: true, noInline: true)
        state.appOptions["com.google.antigravity"] = PerAppOption(bundleID: "com.google.antigravity", asciiMode: true)

        let patches = RimeConfigManager.generatePatches(for: state)
        try RimeConfigManager.writePatches(patches, to: tempDir)

        let reloaded = RimeConfigManager.loadConfig(from: tempDir)
        #expect(reloaded.pageSize == 9)
        #expect(reloaded.lightSchemeID == "macos14")
        #expect(reloaded.darkSchemeID == "macos14_dark")
        #expect(reloaded.fontFace == "PingFangSC-Regular")
        #expect(reloaded.fontPoint == 18)
        #expect(reloaded.candidateLayout == .stacked)
        #expect(reloaded.cornerRadius == 11)
        #expect(reloaded.hilitedCornerRadius == 8)
        #expect(reloaded.enableCommaPeriodPaging == true)
        #expect(reloaded.enabledFuzzyGroups == [.zh_z, .an_ang])
        #expect(reloaded.enabledExtendedTypoGroups == [.ian_ain])
        #expect(reloaded.appOptions["com.apple.Terminal"]?.asciiMode == true)
        #expect(reloaded.appOptions["com.apple.Terminal"]?.noInline == true)
        #expect(reloaded.appOptions["com.google.antigravity"]?.asciiMode == true)
    }

    // MARK: - 4. Dual-Write Skin Precedence Contract & Slash-Path Rule

    @Test("Squirrel dual-write contract updates both style/* and preset_color_schemes/<active_id> without emitting destructive top-level style map")
    func squirrelDualWriteContract() {
        var state = RimeConfigState()
        state.lightSchemeID = "wechat"
        state.darkSchemeID = "wechat_dark"
        state.fontFace = "LXGWWenKai-Regular, PingFangSC-Regular"
        state.fontPoint = 19
        state.labelFontPoint = 14
        state.candidateLayout = .stacked
        state.inlinePreedit = false
        state.cornerRadius = 12
        state.hilitedCornerRadius = 9

        let patches = RimeConfigManager.generatePatches(for: state)
        let parsed = RimeYAML.parse(patches.squirrelCustomYAML)
        let patchMap = parsed.mapValue?["patch"]?.mapValue

        #expect(patchMap?["style"] == nil)
        #expect(patchMap?["style/font_point"]?.intValue == 19)
        #expect(patchMap?["style/candidate_list_layout"]?.stringValue == "stacked")
        #expect(patchMap?["style/inline_preedit"]?.boolValue == false)
        #expect(patchMap?["style/corner_radius"]?.intValue == 12)

        let lightMap = patchMap?["preset_color_schemes/wechat"]?.mapValue
        let darkMap = patchMap?["preset_color_schemes/wechat_dark"]?.mapValue
        #expect(lightMap?["font_point"]?.intValue == 19)
        #expect(lightMap?["label_font_point"]?.intValue == 14)
        #expect(lightMap?["candidate_list_layout"]?.stringValue == "stacked")
        #expect(lightMap?["inline_preedit"]?.boolValue == false)
        #expect(lightMap?["corner_radius"]?.intValue == 12)
        #expect(lightMap?["hilited_corner_radius"]?.intValue == 9)

        #expect(darkMap?["font_point"]?.intValue == 19)
        #expect(darkMap?["candidate_list_layout"]?.stringValue == "stacked")
        #expect(darkMap?["corner_radius"]?.intValue == 12)
    }

    @Test("All 6 curated theme pairs contain valid light & dark schemes")
    func allSixCuratedThemePairsValid() {
        #expect(ThemePresets.curatedPairs.count == 6)
        #expect(ThemePresets.allBuiltInSchemes.count == 12)
        for pair in ThemePresets.curatedPairs {
            #expect(!pair.light.id.isEmpty)
            #expect(!pair.dark.id.isEmpty)
            #expect(pair.light.id != pair.dark.id)
        }
    }

    @Test("FontHelper formats fallback chain properly while keeping empty string untouched for native color Emoji")
    func fontHelperFallbackFormatting() {
        #expect(FontHelper.makeRimeFontFace(primaryPostScript: "") == "")
        #expect(FontHelper.makeRimeFontFace(primaryPostScript: "PingFangSC-Regular") == "PingFangSC-Regular")
        #expect(FontHelper.makeRimeFontFace(primaryPostScript: "LXGWWenKai-Regular") == "LXGWWenKai-Regular, PingFangSC-Regular")
        #expect(FontHelper.primaryPostScriptName(from: "LXGWWenKai-Regular, PingFangSC-Regular") == "LXGWWenKai-Regular")
    }

    // MARK: - 5. Lossless Preservation of Unmanaged User YAML Keys

    @Test("Lossless YAML merging preserves unknown user custom keys, bindings, Chrome inline option, and custom schemes")
    func losslessPreservationOfUnmanagedUserKeys() throws {
        let tempDir = try makeTempDir(prefix: "LosslessMerge")
        defer { try? FileManager.default.removeItem(at: tempDir) }

        try """
        patch:
          switcher/caption: "老玩家选单"
          key_binder/bindings/+:
            - { when: composing, accept: Tab, send: Down }
          menu/page_size: 5
        """.write(to: tempDir.appendingPathComponent("default.custom.yaml"), atomically: true, encoding: .utf8)

        try """
        patch:
          chord_duration: 0.15
          style/base_offset: -1
          app_options/com.google.Chrome/inline: true
          preset_color_schemes/my_secret_theme:
            name: "私藏主题"
            back_color: 0x222222
            candidate_text_color: 0xEEEEEE
            hilited_candidate_back_color: 0x7BAE4F
            hilited_candidate_text_color: 0xFFFFFF
          style/color_scheme: my_secret_theme
          style/color_scheme_dark: my_secret_theme
        """.write(to: tempDir.appendingPathComponent("squirrel.custom.yaml"), atomically: true, encoding: .utf8)

        try """
        patch:
          punctuator/half_shape/@: "@"
          speller/algebra/+:
            - derive/^custom_rule/x/
          grammar:
            language: wanxiang-lts-zh-hans
            collocation_penalty: -15
        """.write(to: tempDir.appendingPathComponent("rime_ice.custom.yaml"), atomically: true, encoding: .utf8)

        var state = RimeConfigManager.loadConfig(from: tempDir)
        #expect(state.lightSchemeID == "my_secret_theme")
        #expect(!state.customUserSchemes.isEmpty)

        state.pageSize = 8
        state.enableCommaPeriodPaging = true
        state.enabledFuzzyGroups = [.n_l]
        state.appOptions["com.apple.Terminal"] = PerAppOption(bundleID: "com.apple.Terminal", asciiMode: true)

        let patches = RimeConfigManager.generatePatches(for: state)

        let defNode = RimeYAML.parse(patches.defaultCustomYAML)
        #expect(defNode.resolvePath("patch/switcher/caption")?.stringValue == "老玩家选单")
        let bindings = defNode.resolvePath("patch/key_binder/bindings/+")?.arrayValue ?? []
        #expect(bindings.count == 3)

        let sqNode = RimeYAML.parse(patches.squirrelCustomYAML)
        #expect(sqNode.resolvePath("patch/chord_duration")?.doubleValue == 0.15)
        #expect(sqNode.resolvePath("patch/style/base_offset")?.intValue == -1)
        #expect(sqNode.resolvePath("patch/app_options/com.google.Chrome/inline")?.boolValue == true)
        #expect(sqNode.resolvePath("patch/app_options/com.apple.Terminal/ascii_mode")?.boolValue == true)

        let iceNode = RimeYAML.parse(patches.activeSchemaCustomYAML)
        #expect(iceNode.resolvePath("patch/punctuator/half_shape/@")?.stringValue == "@")
        #expect(iceNode.resolvePath("patch/grammar/collocation_penalty")?.intValue == -15)
        let algebraPlus = iceNode.resolvePath("patch/speller/algebra/+")?.arrayValue?.compactMap(\.stringValue) ?? []
        #expect(algebraPlus.contains("derive/^custom_rule/x/"))
        #expect(algebraPlus.contains("derive/^n/l/"))
    }

    // MARK: - 6. Double Pinyin Schema, Paging & Grammar Toggle

    @Test("Double pinyin schema ordering and melt_eng / radical_pinyin auxiliary sync")
    func doublePinyinSchemaAndAuxSync() {
        var state = RimeConfigState()
        state.primarySchemaID = "double_pinyin_flypy"
        state.secondarySchemaIDs = ["rime_ice"]
        state.syncDoublePinyinAuxSchemas = true
        state.keepRawDoublePinyinPreedit = true
        state.enableWanxiangGrammar = true

        let patches = RimeConfigManager.generatePatches(for: state)
        #expect(patches.activeSchemaFileName == "double_pinyin_flypy.custom.yaml")

        let defNode = RimeYAML.parse(patches.defaultCustomYAML)
        let schemas = defNode.resolvePath("patch/schema_list")?.arrayValue?.compactMap { $0.mapValue?["schema"]?.stringValue }
        #expect(schemas == ["double_pinyin_flypy", "rime_ice"])

        let flypyNode = RimeYAML.parse(patches.activeSchemaCustomYAML)
        #expect(flypyNode.resolvePath("patch/translator/preedit_format")?.arrayValue?.isEmpty == true)
        #expect(flypyNode.resolvePath("patch/grammar/language")?.stringValue == "wanxiang-lts-zh-hans")

        #expect(patches.meltEngCustomYAML != nil)
        #expect(patches.radicalPinyinCustomYAML != nil)
        let meltNode = RimeYAML.parse(patches.meltEngCustomYAML!)
        #expect(meltNode.resolvePath("patch/speller/algebra/__include")?.stringValue == "melt_eng.schema.yaml:/algebra_double_pinyin_flypy")
    }

    @Test("Disabling Wanxiang grammar cleanly removes grammar and translator contextual keys")
    func disablingWanxiangGrammarRemovesBlock() {
        var state = RimeConfigState()
        state.enableWanxiangGrammar = true
        let enabledPatch = RimeConfigManager.generatePatches(for: state)
        state.rawSchemaCustoms["rime_ice"] = RimeYAML.parse(enabledPatch.activeSchemaCustomYAML)

        state.enableWanxiangGrammar = false
        let disabledPatch = RimeConfigManager.generatePatches(for: state)
        let parsed = RimeYAML.parse(disabledPatch.activeSchemaCustomYAML)
        #expect(parsed.resolvePath("patch/grammar") == nil)
        #expect(parsed.resolvePath("patch/translator/contextual_suggestions") == nil)
        #expect(parsed.resolvePath("patch/translator/max_homophones") == nil)
    }

    @Test("Comma and period paging toggle adds and removes bindings cleanly")
    func commaPeriodPagingToggle() {
        var state = RimeConfigState()
        state.enableCommaPeriodPaging = true
        let onPatch = RimeConfigManager.generatePatches(for: state)
        #expect(RimeYAML.parse(onPatch.defaultCustomYAML).resolvePath("patch/key_binder/bindings/+")?.arrayValue?.count == 2)

        state.rawDefaultCustom = RimeYAML.parse(onPatch.defaultCustomYAML)
        state.enableCommaPeriodPaging = false
        let offPatch = RimeConfigManager.generatePatches(for: state)
        #expect(RimeYAML.parse(offPatch.defaultCustomYAML).resolvePath("patch/key_binder/bindings/+") == nil)
    }

    // MARK: - 7. Idempotent Fuzzy Pinyin & Typo Auto-Correction

    @Test("Fuzzy pinyin speller/algebra/+ is strictly idempotent across repeated saves")
    func fuzzyPinyinAlgebraIdempotency() throws {
        let tempDir = try makeTempDir(prefix: "IdempotentAlgebra")
        defer { try? FileManager.default.removeItem(at: tempDir) }

        var state = RimeConfigState()
        state.enabledFuzzyGroups = [.zh_z, .sh_s, .in_ing]
        state.enabledExtendedTypoGroups = [.an_na]

        for _ in 0..<4 {
            let patches = RimeConfigManager.generatePatches(for: state)
            try RimeConfigManager.writePatches(patches, to: tempDir)
            state = RimeConfigManager.loadConfig(from: tempDir)
        }

        let finalPatches = RimeConfigManager.generatePatches(for: state)
        let node = RimeYAML.parse(finalPatches.activeSchemaCustomYAML)
        let rules = node.resolvePath("patch/speller/algebra/+")?.arrayValue?.compactMap(\.stringValue) ?? []

        #expect(rules.count == Set(rules).count)
        #expect(rules.contains("derive/^zh/z/"))
        #expect(rules.contains("derive/^z([^h])/zh$1/"))
        #expect(rules.contains("derive/ing$/in/"))
        #expect(rules.contains("derive/([wrtypsdfghklzcbnm])an$/$1na/"))
        #expect(rules.contains("abbrev/^([a-z]).+$/$1/"))

        state.enabledFuzzyGroups.removeAll()
        state.enabledExtendedTypoGroups.removeAll()
        let cleared = RimeConfigManager.generatePatches(for: state)
        #expect(RimeYAML.parse(cleared.activeSchemaCustomYAML).resolvePath("patch/speller/algebra/+") == nil)
    }

    @Test("Final-only fuzzy pinyin does not unnecessarily append initial consonant abbrev rule")
    func finalOnlyFuzzyDoesNotAppendInitialAbbrev() {
        var state = RimeConfigState()
        state.enabledFuzzyGroups = [.an_ang, .en_eng]
        let patches = RimeConfigManager.generatePatches(for: state)
        let rules = RimeYAML.parse(patches.activeSchemaCustomYAML)
            .resolvePath("patch/speller/algebra/+")?.arrayValue?.compactMap(\.stringValue) ?? []
        #expect(rules.contains("derive/ang$/an/"))
        #expect(!rules.contains(FuzzyPinyinGroup.initialAbbrevCompletionRule))
    }

    @Test("Disabling built-in rime-ice typo group filters base speller/algebra cleanly")
    func disablingBuiltInTypoGroupFiltersBaseAlgebra() {
        var state = RimeConfigState()
        state.enabledBuiltInTypoGroups.remove(.ao_oa)

        let patches = RimeConfigManager.generatePatches(for: state)
        let node = RimeYAML.parse(patches.activeSchemaCustomYAML)
        #expect(node.resolvePath("patch/speller/algebra/+") == nil)
        let fullRules = node.resolvePath("patch/speller/algebra")?.arrayValue?.compactMap(\.stringValue) ?? []
        #expect(!fullRules.isEmpty)
        #expect(!fullRules.contains("derive/([rtypsdghklzcbnm])ao$/$1oa/"))
        #expect(fullRules.contains("abbrev/^([a-z]).+$/$1/"))
    }

    // MARK: - 8. Backup Snapshots, Restore & Rolling Pruning

    @Test("BackupManager creates, prunes lightweight rolling snapshots, and restores with before_restore protection")
    func backupCreatePruneAndRestore() throws {
        let tempRoot = try makeTempDir(prefix: "BackupSuite")
        defer { try? FileManager.default.removeItem(at: tempRoot) }

        let rimeDir = tempRoot.appendingPathComponent("Rime")
        let backupsDir = tempRoot.appendingPathComponent("Backups")
        try FileManager.default.createDirectory(at: rimeDir, withIntermediateDirectories: true)

        try "patch:\n  menu/page_size: 6\n".write(to: rimeDir.appendingPathComponent("default.custom.yaml"), atomically: true, encoding: .utf8)
        let userDBDir = rimeDir.appendingPathComponent("rime_ice.userdb")
        try FileManager.default.createDirectory(at: userDBDir, withIntermediateDirectories: true)
        try "USER_FREQ_DATA".write(to: userDBDir.appendingPathComponent("0001.ldb"), atomically: true, encoding: .utf8)

        let manager = BackupManager(backupsRoot: backupsDir, maxRollingConfigPatches: 3)
        let manualSnap = try manager.createSnapshot(from: rimeDir, kind: .manual, note: "V1")

        try "patch:\n  menu/page_size: 9\n".write(to: rimeDir.appendingPathComponent("default.custom.yaml"), atomically: true, encoding: .utf8)
        for i in 1...5 {
            _ = try manager.createSnapshot(from: rimeDir, kind: .configPatch, note: "Auto \(i)")
        }

        let listed = manager.listSnapshots()
        #expect(listed.filter { $0.metadata.kind == .configPatch }.count == 3)
        #expect(listed.filter { $0.metadata.kind == .manual }.count == 1)

        try manager.restoreSnapshot(manualSnap, to: rimeDir, createSafetySnapshot: true)
        let restoredText = try String(contentsOf: rimeDir.appendingPathComponent("default.custom.yaml"), encoding: .utf8)
        #expect(restoredText.contains("menu/page_size: 6"))
        #expect(try String(contentsOf: userDBDir.appendingPathComponent("0001.ldb"), encoding: .utf8) == "USER_FREQ_DATA")
        #expect(manager.listSnapshots().contains { $0.metadata.kind == .beforeRestore })
    }

    // MARK: - 9. Atomic Rime-Ice ZIP & Wanxiang Gram Installer

    @Test("RimeInstallerService atomically installs rime-ice zip while preserving installation.yaml, userdb, gram, and custom_phrase")
    func rimeIceInstallerPreservesUserAssets() throws {
        let tempRoot = try makeTempDir(prefix: "InstallerSuite")
        defer { try? FileManager.default.removeItem(at: tempRoot) }

        let rimeDir = tempRoot.appendingPathComponent("Rime")
        let backupsDir = tempRoot.appendingPathComponent("Backups")
        let zipPayloadDir = tempRoot.appendingPathComponent("rime-ice-release")
        let zipFileURL = tempRoot.appendingPathComponent("full.zip")

        try FileManager.default.createDirectory(at: rimeDir, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: zipPayloadDir, withIntermediateDirectories: true)

        try "installation_id: 'precious-uuid-1234'\n".write(to: rimeDir.appendingPathComponent("installation.yaml"), atomically: true, encoding: .utf8)
        try "var:\n  previously_selected_schema: rime_ice\n".write(to: rimeDir.appendingPathComponent("user.yaml"), atomically: true, encoding: .utf8)
        let userDB = rimeDir.appendingPathComponent("rime_ice.userdb")
        try FileManager.default.createDirectory(at: userDB, withIntermediateDirectories: true)
        try "MY_LEARNED_WORDS_10_YEARS".write(to: userDB.appendingPathComponent("LOG"), atomically: true, encoding: .utf8)
        try "MOCK_GRAM_BINARY".write(to: rimeDir.appendingPathComponent("wanxiang-lts-zh-hans.gram"), atomically: true, encoding: .utf8)
        try "我的专属短语\twdzs\t1\n".write(to: rimeDir.appendingPathComponent("custom_phrase.txt"), atomically: true, encoding: .utf8)
        try "patch:\n  menu/page_size: 8\n".write(to: rimeDir.appendingPathComponent("default.custom.yaml"), atomically: true, encoding: .utf8)

        let buildDir = rimeDir.appendingPathComponent("build")
        try FileManager.default.createDirectory(at: buildDir, withIntermediateDirectories: true)
        try "STALE_PRISM".write(to: buildDir.appendingPathComponent("rime_ice.prism.bin"), atomically: true, encoding: .utf8)

        try "schema:\n  schema_id: rime_ice\n  version: \"2026-09-01\"\n".write(
            to: zipPayloadDir.appendingPathComponent("rime_ice.schema.yaml"),
            atomically: true,
            encoding: .utf8
        )
        try "config_version: '2026-09-01'\nschema_list:\n  - schema: rime_ice\n".write(
            to: zipPayloadDir.appendingPathComponent("default.yaml"),
            atomically: true,
            encoding: .utf8
        )
        try "template phrase\ttmp\n".write(
            to: zipPayloadDir.appendingPathComponent("custom_phrase.txt"),
            atomically: true,
            encoding: .utf8
        )

        let dittoZip = Process()
        dittoZip.executableURL = URL(fileURLWithPath: "/usr/bin/ditto")
        dittoZip.arguments = ["-c", "-k", "--keepParent", zipPayloadDir.path, zipFileURL.path]
        try dittoZip.run()
        dittoZip.waitUntilExit()
        #expect(dittoZip.terminationStatus == 0)

        let bkManager = BackupManager(backupsRoot: backupsDir)
        let snap = try RimeInstallerService.installRimeIce(
            fromZipURL: zipFileURL,
            to: rimeDir,
            backupManager: bkManager,
            preserveCustomYAMLs: true
        )

        #expect(snap.metadata.kind == .fullBeforeInstall)
        #expect(!FileManager.default.fileExists(atPath: buildDir.path))

        let diag = RimeConfigManager.diagnoseEnvironment(rimeDir: rimeDir, isSandbox: true)
        #expect(diag.rimeIceInstalled)
        #expect(diag.rimeIceVersion == "2026-09-01")
        #expect(diag.wanxiangGramInstalled)

        #expect(try String(contentsOf: rimeDir.appendingPathComponent("installation.yaml"), encoding: .utf8).contains("precious-uuid-1234"))
        #expect(try String(contentsOf: userDB.appendingPathComponent("LOG"), encoding: .utf8) == "MY_LEARNED_WORDS_10_YEARS")
        #expect(try String(contentsOf: rimeDir.appendingPathComponent("custom_phrase.txt"), encoding: .utf8) == "我的专属短语\twdzs\t1\n")
        #expect(try String(contentsOf: rimeDir.appendingPathComponent("default.custom.yaml"), encoding: .utf8).contains("menu/page_size: 8"))
    }

    @Test("RimeInstallerService rejects invalid zip archive without rime_ice.schema.yaml")
    func rimeIceInstallerRejectsInvalidArchive() throws {
        let tempRoot = try makeTempDir(prefix: "InvalidArchive")
        defer { try? FileManager.default.removeItem(at: tempRoot) }

        let dummyDir = tempRoot.appendingPathComponent("dummy")
        let zipURL = tempRoot.appendingPathComponent("bad.zip")
        try FileManager.default.createDirectory(at: dummyDir, withIntermediateDirectories: true)
        try "hello".write(to: dummyDir.appendingPathComponent("readme.txt"), atomically: true, encoding: .utf8)

        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/ditto")
        proc.arguments = ["-c", "-k", dummyDir.path, zipURL.path]
        try proc.run()
        proc.waitUntilExit()

        let bkManager = BackupManager(backupsRoot: tempRoot.appendingPathComponent("Backups"))
        #expect(throws: InstallerError.invalidRimeIceArchive) {
            try RimeInstallerService.installRimeIce(fromZipURL: zipURL, to: tempRoot.appendingPathComponent("Rime"), backupManager: bkManager)
        }
    }

    @Test("Local Wanxiang .gram importer copies atomically and rejects zero-byte files")
    func wanxiangLocalGramImport() throws {
        let tempRoot = try makeTempDir(prefix: "GramImport")
        defer { try? FileManager.default.removeItem(at: tempRoot) }

        let rimeDir = tempRoot.appendingPathComponent("Rime")
        let emptyGram = tempRoot.appendingPathComponent("empty.gram")
        try Data().write(to: emptyGram)

        #expect(throws: InstallerError.self) {
            try RimeInstallerService.installWanxiangGram(fromLocalFileURL: emptyGram, to: rimeDir)
        }

        let validGram = tempRoot.appendingPathComponent("mock.gram")
        try Data(repeating: 0xAB, count: 2048).write(to: validGram)
        try RimeInstallerService.installWanxiangGram(fromLocalFileURL: validGram, to: rimeDir)

        let diag = RimeConfigManager.diagnoseEnvironment(rimeDir: rimeDir, isSandbox: true)
        #expect(diag.wanxiangGramInstalled)
        #expect(diag.wanxiangGramSizeBytes == 2048)
    }

    // MARK: - 10. Sandbox Guard Verification

    @Test("Sandbox guard NEVER executes Squirrel --reload when operating on a sandbox directory")
    func sandboxGuardNeverInvokesSquirrelReload() async throws {
        let tempRoot = try makeTempDir(prefix: "SandboxGuard")
        defer { try? FileManager.default.removeItem(at: tempRoot) }

        let sandboxDir = tempRoot.appendingPathComponent("SandboxRime")
        let fakeLiveDir = tempRoot.appendingPathComponent("SimulatedLiveRime")
        let bkManager = BackupManager(backupsRoot: tempRoot.appendingPathComponent("Backups"))

        final class ReloadCounter: @unchecked Sendable {
            var count = 0
        }
        let counter = ReloadCounter()

        let patches = RimeConfigManager.generatePatches(for: RimeConfigState())

        let sandboxOutcome = try await SquirrelDeployService.saveAndDeploy(
            patches: patches,
            to: sandboxDir,
            backupManager: bkManager,
            liveDir: fakeLiveDir,
            customReloadExecutor: {
                counter.count += 1
                return 0
            }
        )
        if case .savedToSandbox = sandboxOutcome {
            // Expected
        } else {
            Issue.record("Expected .savedToSandbox, got \(sandboxOutcome)")
        }
        #expect(counter.count == 0)
        #expect(FileManager.default.fileExists(atPath: sandboxDir.appendingPathComponent("squirrel.custom.yaml").path))

        let liveOutcome = try await SquirrelDeployService.saveAndDeploy(
            patches: patches,
            to: fakeLiveDir,
            backupManager: bkManager,
            liveDir: fakeLiveDir,
            customReloadExecutor: {
                counter.count += 1
                return 0
            }
        )
        if case .deployedLive(_, let code) = liveOutcome {
            #expect(code == 0)
        } else {
            Issue.record("Expected .deployedLive")
        }
        #expect(counter.count == 1)
    }

    @Test("cloneConfigToSandbox copies only YAML and custom_phrase files safely")
    func cloneConfigToSandbox() throws {
        let tempRoot = try makeTempDir(prefix: "CloneSandbox")
        defer { try? FileManager.default.removeItem(at: tempRoot) }

        let src = tempRoot.appendingPathComponent("Src")
        let dst = tempRoot.appendingPathComponent("Dst")
        try FileManager.default.createDirectory(at: src, withIntermediateDirectories: true)
        try "patch:\n  menu/page_size: 7\n".write(to: src.appendingPathComponent("default.custom.yaml"), atomically: true, encoding: .utf8)
        try "huge".write(to: src.appendingPathComponent("wanxiang-lts-zh-hans.gram"), atomically: true, encoding: .utf8)

        try SquirrelDeployService.cloneConfigToSandbox(from: src, to: dst)
        #expect(FileManager.default.fileExists(atPath: dst.appendingPathComponent("default.custom.yaml").path))
        #expect(!FileManager.default.fileExists(atPath: dst.appendingPathComponent("wanxiang-lts-zh-hans.gram").path))
    }

    // MARK: - 11. Diff Engine & App Scanner Categorization

    @Test("YAMLDiffEngine accurately marks added, removed, and unchanged lines")
    func yamlDiffEngine() {
        let oldYAML = """
        patch:
          menu/page_size: 5
          style/color_scheme: apathy
        """
        let newYAML = """
        patch:
          menu/page_size: 7
          style/color_scheme: apathy
          app_options/com.apple.Terminal/ascii_mode: true
        """

        let diff = YAMLDiffEngine.diff(oldText: oldYAML, newText: newYAML)
        #expect(diff.contains { $0.kind == .removed && $0.text.contains("menu/page_size: 5") })
        #expect(diff.contains { $0.kind == .added && $0.text.contains("menu/page_size: 7") })
        #expect(diff.contains { $0.kind == .added && $0.text.contains("com.apple.Terminal") })
        #expect(diff.contains { $0.kind == .unchanged && $0.text.contains("style/color_scheme: apathy") })
    }

    @Test("AppScannerService categorizes developer tools and inspects .app Info.plist bundles")
    func appScannerCategorizationAndInspection() throws {
        #expect(AppScannerService.isRecommendedDevTool(bundleID: "com.apple.Terminal"))
        #expect(AppScannerService.isRecommendedDevTool(bundleID: "com.google.antigravity"))
        #expect(AppScannerService.isRecommendedDevTool(bundleID: "com.todesktop.230313mzl4w4u92"))
        #expect(AppScannerService.isRecommendedDevTool(bundleID: "com.jetbrains.intellij"))
        #expect(AppScannerService.isTerminalApp(bundleID: "com.mitchellh.ghostty"))
        #expect(!AppScannerService.isRecommendedDevTool(bundleID: "com.tencent.xinWeChat"))

        let tempRoot = try makeTempDir(prefix: "MockAppScan")
        defer { try? FileManager.default.removeItem(at: tempRoot) }
        let mockApp = tempRoot.appendingPathComponent("MockEditor.app/Contents")
        try FileManager.default.createDirectory(at: mockApp, withIntermediateDirectories: true)
        let plist: NSDictionary = [
            "CFBundleIdentifier": "com.jetbrains.pycharm",
            "CFBundleDisplayName": "PyCharm Pro"
        ]
        plist.write(to: mockApp.appendingPathComponent("Info.plist"), atomically: true)

        let scanned = AppScannerService.inspectAppBundle(at: tempRoot.appendingPathComponent("MockEditor.app"))
        #expect(scanned?.bundleID == "com.jetbrains.pycharm")
        #expect(scanned?.category == .terminalAndIDE)
    }

    // MARK: - 12. Dictionary Labels & Version Detection / Comparison

    @Test("DictionaryPackageOption keeps concise titles with only recommended badge")
    func dictionaryPackageConciseTitles() {
        #expect(DictionaryPackageOption.rimeIce.title == "雾凇拼音（推荐）")
        #expect(DictionaryPackageOption.rimeFrost.title == "白霜拼音")
        #expect(DictionaryPackageOption.customZip.title == "自定义词库")
    }

    @Test("DictionaryVersionService normalizes dates and compares local vs remote versions accurately")
    func dictionaryVersionComparison() {
        #expect(DictionaryVersionService.extractNormalizedDate(from: "2026.01.06") == "2026-01-06")
        #expect(DictionaryVersionService.extractNormalizedDate(from: "2026-4-6") == "2026-04-06")
        #expect(DictionaryVersionService.extractNormalizedDate(from: "v20260406") == "2026-04-06")
        #expect(DictionaryVersionService.extractNormalizedDate(from: "2026-04-06T08:30:00Z") == "2026-04-06")

        #expect(DictionaryVersionService.compareVersions(local: "2026-04-06", remote: "2026.04.06") == .upToDate)
        #expect(DictionaryVersionService.compareVersions(local: "2026-05-01", remote: "2026.04.06") == .upToDate)
        #expect(DictionaryVersionService.compareVersions(local: "2026-01-06", remote: "2026.04.06") == .updateAvailable)
        #expect(DictionaryVersionService.compareVersions(local: "2026-01-06", remote: "nightly", remotePublishedDate: "2026-04-06") == .updateAvailable)
        #expect(DictionaryVersionService.compareVersions(local: nil, remote: "2026.04.06") == .unknownLocalVersion)
    }

    @Test("DictionaryVersionService detects latest local YAML dict version and prefers saved metadata")
    func dictionaryLocalVersionDetection() throws {
        let tempRoot = try makeTempDir(prefix: "DictVersion")
        defer { try? FileManager.default.removeItem(at: tempRoot) }

        let cnDicts = tempRoot.appendingPathComponent("cn_dicts")
        try FileManager.default.createDirectory(at: cnDicts, withIntermediateDirectories: true)
        try """
        schema:
          schema_id: rime_ice
          version: "2024-02-21"
        """.write(to: tempRoot.appendingPathComponent("rime_ice.schema.yaml"), atomically: true, encoding: .utf8)
        try """
        ---
        name: base
        version: "2026-04-06"
        ...
        测试\tce shi
        """.write(to: cnDicts.appendingPathComponent("base.dict.yaml"), atomically: true, encoding: .utf8)

        let detectedFromYAML = DictionaryVersionService.detectLocalVersion(for: .rimeIce, in: tempRoot)
        #expect(detectedFromYAML == "2026-04-06")

        let diag = RimeConfigManager.diagnoseEnvironment(rimeDir: tempRoot, isSandbox: true)
        #expect(diag.installedDictVersion == "2026-04-06")

        // Saved metadata takes precedence
        let meta = InstalledDictionaryMetadata(packageID: DictionaryPackageOption.rimeIce.rawValue, version: "2026.05.10", publishedDate: "2026-05-10")
        try DictionaryVersionService.saveMetadata(meta, to: tempRoot)
        let detectedFromMeta = DictionaryVersionService.detectLocalVersion(for: .rimeIce, in: tempRoot)
        #expect(detectedFromMeta == "2026.05.10")
    }
}
