import SwiftUI
import AppKit
import SquirrelMateCore

struct AppearancePanel: View {
    @Bindable var vm: AppViewModel
    @State private var fontSearchText: String = ""
    @State private var showCustomColorEditor: Bool = false

    private var primaryFontPS: String {
        FontHelper.primaryPostScriptName(from: vm.config.fontFace)
    }

    private var wenKaiInstalled: Bool {
        FontHelper.isFontInstalled(FontHelper.wenKaiPostScript)
    }

    private var filteredFonts: [InstalledFontItem] {
        let q = fontSearchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return vm.installedFonts }
        return vm.installedFonts.filter {
            $0.displayName.localizedCaseInsensitiveContains(q)
                || $0.familyName.localizedCaseInsensitiveContains(q)
                || $0.postScriptName.localizedCaseInsensitiveContains(q)
        }
    }

    var body: some View {
        Form {
            // 1. Curated Theme Gallery
            Section {
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                    ForEach(ThemePresets.curatedPairs) { pair in
                        themePairCard(pair)
                    }
                }
                .padding(.vertical, 4)

                if !vm.config.customUserSchemes.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("检测到的自定义皮肤（已无损保留）")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                        HStack(spacing: 8) {
                            ForEach(vm.config.customUserSchemes) { custom in
                                let isActive = vm.config.lightSchemeID == custom.id || vm.config.darkSchemeID == custom.id
                                Button {
                                    vm.config.lightSchemeID = custom.id
                                    vm.config.darkSchemeID = custom.id
                                } label: {
                                    HStack(spacing: 6) {
                                        Circle()
                                            .fill(custom.hilitedCandidateBackColor.swiftUIColor(colorSpace: custom.colorSpace))
                                            .frame(width: 10, height: 10)
                                        Text("\(custom.name) (\(custom.id))")
                                            .font(.caption.weight(.medium))
                                        if isActive {
                                            Image(systemName: "checkmark.circle.fill")
                                                .foregroundStyle(Color.accentColor)
                                                .font(.caption)
                                        }
                                    }
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .background(isActive ? Color.accentColor.opacity(0.15) : Color.secondary.opacity(0.08), in: Capsule())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }

                // Independent Light & Dark scheme mix-and-match pickers
                let sortedSchemes = vm.config.schemes.values.sorted { $0.id < $1.id }
                HStack(spacing: 16) {
                    Picker("浅色系统使用皮肤", selection: $vm.config.lightSchemeID) {
                        ForEach(sortedSchemes) { s in
                            Text("\(s.name) (\(s.id))").tag(s.id)
                        }
                    }
                    Picker("深色系统使用皮肤", selection: $vm.config.darkSchemeID) {
                        ForEach(sortedSchemes) { s in
                            Text("\(s.name) (\(s.id))").tag(s.id)
                        }
                    }
                }
            } header: {
                Text("精选亮/暗成对预设皮肤（点击即刻在顶部预览生效）")
            }

            // 2. Font & Size Visual Controls
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    Text("常用推荐字体快捷选择")
                        .font(.subheadline.weight(.medium))

                    HStack(spacing: 8) {
                        quickFontButton(
                            title: "霞鹜文楷",
                            subtitle: wenKaiInstalled ? "已安装 · 温润书卷气" : "未安装 LXGWWenKai",
                            targetPostScript: FontHelper.wenKaiPostScript,
                            isSelected: primaryFontPS == FontHelper.wenKaiPostScript
                        )

                        quickFontButton(
                            title: "苹方-简",
                            subtitle: "macOS 现代清晰默认",
                            targetPostScript: FontHelper.pingFangPostScript,
                            isSelected: primaryFontPS == FontHelper.pingFangPostScript
                        )

                        quickFontButton(
                            title: "系统原生留空 (\"\")",
                            subtitle: "完美保留 🈶🈚️🉑 彩色 Emoji",
                            targetPostScript: "",
                            isSelected: vm.config.fontFace.trimmingCharacters(in: .whitespaces).isEmpty
                        )
                    }
                }
                .padding(.vertical, 2)

                HStack {
                    TextField("搜索本机已安装字体...", text: $fontSearchText)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 190)

                    Picker("系统字体库", selection: Binding(
                        get: { primaryFontPS },
                        set: { chosenPS in
                            vm.config.fontFace = FontHelper.makeRimeFontFace(primaryPostScript: chosenPS)
                        }
                    )) {
                        Text("系统默认（留空保留彩色 Emoji）").tag("")
                        if !primaryFontPS.isEmpty && !filteredFonts.contains(where: { $0.postScriptName == primaryFontPS }) {
                            Text("当前配置：\(primaryFontPS)").tag(primaryFontPS)
                        }
                        ForEach(filteredFonts) { f in
                            Text("\(f.displayName) (\(f.postScriptName))").tag(f.postScriptName)
                        }
                    }
                }

                LabeledContent("实际写入 font_face") {
                    Text(vm.config.fontFace.isEmpty ? "\"\" (系统原生回退)" : vm.config.fontFace)
                        .font(.system(.caption, design: .monospaced))
                        .foregroundStyle(.secondary)
                }

                sliderRow(title: "候选词字号 (font_point)", value: $vm.config.fontPoint, range: 12...24, step: 1, unit: "pt")
                sliderRow(title: "序号字号 (label_font_point)", value: $vm.config.labelFontPoint, range: 8...18, step: 1, unit: "pt")
                sliderRow(title: "注解字号 (comment_font_point)", value: $vm.config.commentFontPoint, range: 10...18, step: 1, unit: "pt")
            } header: {
                Text("字体与字号（自动同步至全局 style 与当前激活皮肤）")
            }

            // 3. Layout, Preedit & Corner Radius
            Section {
                Picker("候选词排列方向", selection: $vm.config.candidateLayout) {
                    Text("横排单行 (linear · 现代清爽)").tag(CandidateListLayout.linear)
                    Text("竖排列表 (stacked · 视线集中)").tag(CandidateListLayout.stacked)
                }
                .pickerStyle(.segmented)

                Toggle(isOn: $vm.config.inlinePreedit) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("单行模式：将拼音内嵌到打字光标处 (inline_preedit)")
                        Text("开启后悬浮候选框仅显示单行候选词（微信/原生输入法同款）；关闭则在候选框内部第一行显示拼音。")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                sliderRow(title: "候选框外圆角 (corner_radius)", value: $vm.config.cornerRadius, range: 0...16, step: 1, unit: "pt")
                sliderRow(title: "高亮选中块内圆角 (hilited_corner_radius)", value: $vm.config.hilitedCornerRadius, range: 0...16, step: 1, unit: "pt")

                Toggle("启用毛玻璃磨砂背景质感 (translucency)", isOn: $vm.config.translucency)
            } header: {
                Text("排版布局与圆角")
            }

            // 4. Advanced ABGR Color Fine-Tuning
            Section {
                DisclosureGroup(
                    "高级微调：自定义当前\(vm.previewDarkMode ? "深色" : "浅色")皮肤色板（自动转换 Rime 0xAABBGGRR 反序色值）",
                    isExpanded: $showCustomColorEditor
                ) {
                    let editingDark = vm.previewDarkMode
                    let current = editingDark ? vm.config.activeDarkScheme : vm.config.activeLightScheme

                    VStack(spacing: 10) {
                        rimeColorPickerRow(
                            label: "候选框背景色 (back_color)",
                            rimeColor: current.backColor,
                            colorSpace: current.colorSpace
                        ) { newCol in
                            vm.updateSchemeColor(forDark: editingDark) { $0.backColor = newCol; $0.borderColor = newCol }
                        }

                        rimeColorPickerRow(
                            label: "第一候选高亮底色 (hilited_candidate_back_color)",
                            rimeColor: current.hilitedCandidateBackColor,
                            colorSpace: current.colorSpace
                        ) { newCol in
                            vm.updateSchemeColor(forDark: editingDark) { $0.hilitedCandidateBackColor = newCol }
                        }

                        rimeColorPickerRow(
                            label: "第一候选高亮字色 (hilited_candidate_text_color)",
                            rimeColor: current.hilitedCandidateTextColor,
                            colorSpace: current.colorSpace
                        ) { newCol in
                            vm.updateSchemeColor(forDark: editingDark) { $0.hilitedCandidateTextColor = newCol }
                        }

                        rimeColorPickerRow(
                            label: "普通候选文字颜色 (candidate_text_color)",
                            rimeColor: current.candidateTextColor,
                            colorSpace: current.colorSpace
                        ) { newCol in
                            vm.updateSchemeColor(forDark: editingDark) { $0.candidateTextColor = newCol }
                        }

                        rimeColorPickerRow(
                            label: "候选序号颜色 (label_color)",
                            rimeColor: current.labelColor,
                            colorSpace: current.colorSpace
                        ) { newCol in
                            vm.updateSchemeColor(forDark: editingDark) { $0.labelColor = newCol }
                        }

                        if ThemePresets.allBuiltInSchemes[current.id] != nil {
                            HStack {
                                Spacer()
                                Button("重置此皮肤为预设默认色") {
                                    vm.resetActiveSchemeColorsToPreset()
                                }
                                .controlSize(.small)
                            }
                        }
                    }
                    .padding(.top, 8)
                }
            } header: {
                Text("高级调色板")
            }
        }
        .formStyle(.grouped)
    }

    // MARK: - Subviews

    @ViewBuilder
    private func themePairCard(_ pair: ThemePairPreset) -> some View {
        let isSelected = (vm.config.lightSchemeID == pair.light.id && vm.config.darkSchemeID == pair.dark.id)

        Button {
            vm.applyThemePair(pair)
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                // Mini Light & Dark Swatch Preview Strip
                HStack(spacing: 5) {
                    miniSchemeSwatch(pair.light, label: "浅")
                    miniSchemeSwatch(pair.dark, label: "深")
                }

                HStack(alignment: .firstTextBaseline) {
                    Text(pair.title)
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    Spacer(minLength: 2)
                    if isSelected {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(Color.accentColor)
                            .font(.system(size: 13))
                    } else {
                        Text(pair.tag)
                            .font(.system(size: 9.5, weight: .medium))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1.5)
                            .background(.quaternary, in: Capsule())
                    }
                }

                Text(pair.subtitle)
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .padding(10)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(isSelected ? Color.accentColor.opacity(0.10) : Color.secondary.opacity(0.05))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(isSelected ? Color.accentColor : Color.primary.opacity(0.08), lineWidth: isSelected ? 1.6 : 0.8)
            )
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private func miniSchemeSwatch(_ s: RimeColorScheme, label: String) -> some View {
        let cs = s.colorSpace
        HStack(spacing: 4) {
            HStack(spacing: 2) {
                Text("1")
                    .font(.system(size: 9, weight: .medium))
                    .foregroundStyle(s.hilitedCandidateLabelColor.swiftUIColor(colorSpace: cs))
                Text(label)
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(s.hilitedCandidateTextColor.swiftUIColor(colorSpace: cs))
            }
            .padding(.horizontal, 5)
            .padding(.vertical, 2.5)
            .background(
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(s.hilitedCandidateBackColor.swiftUIColor(colorSpace: cs))
            )

            Text("2词")
                .font(.system(size: 10))
                .foregroundStyle(s.candidateTextColor.swiftUIColor(colorSpace: cs))
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 5)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .fill(s.backColor.swiftUIColor(colorSpace: cs))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.12), lineWidth: 0.6)
        )
    }

    @ViewBuilder
    private func quickFontButton(title: String, subtitle: String, targetPostScript: String, isSelected: Bool) -> some View {
        Button {
            vm.config.fontFace = FontHelper.makeRimeFontFace(primaryPostScript: targetPostScript)
        } label: {
            VStack(alignment: .leading, spacing: 3) {
                HStack {
                    Text(title)
                        .font(.system(size: 12.5, weight: .semibold))
                    Spacer()
                    if isSelected {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(Color.accentColor)
                            .font(.caption)
                    }
                }
                Text(subtitle)
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .padding(9)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(isSelected ? Color.accentColor.opacity(0.12) : Color.secondary.opacity(0.06))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(isSelected ? Color.accentColor : Color.clear, lineWidth: 1.2)
            )
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private func sliderRow(title: String, value: Binding<Double>, range: ClosedRange<Double>, step: Double, unit: String) -> some View {
        HStack(spacing: 12) {
            Text(title)
                .frame(minWidth: 190, alignment: .leading)
            Slider(value: value, in: range, step: step)
            Text("\(Int(value.wrappedValue)) \(unit)")
                .font(.system(.body, design: .monospaced))
                .frame(width: 52, alignment: .trailing)
            Stepper("", value: value, in: range, step: step)
                .labelsHidden()
        }
    }

    @ViewBuilder
    private func rimeColorPickerRow(
        label: String,
        rimeColor: RimeColor,
        colorSpace: RimeColorSpace,
        onChange: @escaping (RimeColor) -> Void
    ) -> some View {
        HStack {
            Text(label)
                .font(.subheadline)
            Spacer()
            Text("Rime: \(rimeColor.rimeHexString)")
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 6)
                .padding(.vertical, 2)
                .background(.quaternary, in: RoundedRectangle(cornerRadius: 4))

            ColorPicker(
                "",
                selection: Binding(
                    get: { rimeColor.swiftUIColor(colorSpace: colorSpace) },
                    set: { newSwiftUIColor in
                        let nsCol = NSColor(newSwiftUIColor)
                        onChange(RimeColor(nsColor: nsCol, colorSpace: colorSpace))
                    }
                ),
                supportsOpacity: true
            )
            .labelsHidden()
        }
    }
}
