import SwiftUI
import AppKit
import SquirrelMateCore

struct AppearancePanel: View {
    @Bindable var vm: AppViewModel
    @State private var showFontPickerSheet: Bool = false
    @State private var showSkinImportSheet: Bool = false
    @State private var showAdvancedAppearance: Bool = false
    @State private var showCustomColorEditor: Bool = false

    private var primaryFontPS: String {
        FontHelper.primaryPostScriptName(from: vm.config.fontFace)
    }

    private var wenKaiInstalled: Bool {
        FontHelper.isFontInstalled(FontHelper.wenKaiPostScript)
    }

    private var currentFontLabel: String {
        if primaryFontPS.isEmpty { return "系统默认（支持彩色 Emoji）" }
        if primaryFontPS == FontHelper.wenKaiPostScript { return "霞鹜文楷" }
        if primaryFontPS == FontHelper.pingFangPostScript { return "苹方-简" }
        return vm.installedFonts.first(where: { $0.postScriptName == primaryFontPS })?.displayName ?? primaryFontPS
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

                HStack(spacing: 10) {
                    Button {
                        showSkinImportSheet = true
                    } label: {
                        Label("粘贴导入社区皮肤 YAML…", systemImage: "square.and.arrow.down")
                    }
                    .controlSize(.small)

                    Button {
                        vm.copyActiveSkinYAMLToClipboard()
                    } label: {
                        Label("复制分享当前皮肤", systemImage: "square.and.arrow.up")
                    }
                    .controlSize(.small)

                    Spacer()
                }
            } header: {
                Text("选择皮肤主题")
            }

            // 2. Simple Font & Size Controls (No heavy 1000-item Picker!)
            Section {
                HStack(spacing: 8) {
                    quickFontButton(
                        title: "霞鹜文楷",
                        subtitle: wenKaiInstalled ? "温润手写风" : "本机未安装",
                        targetPostScript: FontHelper.wenKaiPostScript,
                        isSelected: primaryFontPS == FontHelper.wenKaiPostScript
                    )

                    quickFontButton(
                        title: "苹方-简",
                        subtitle: "现代清晰",
                        targetPostScript: FontHelper.pingFangPostScript,
                        isSelected: primaryFontPS == FontHelper.pingFangPostScript
                    )

                    quickFontButton(
                        title: "系统默认",
                        subtitle: "彩色 Emoji 最佳",
                        targetPostScript: "",
                        isSelected: primaryFontPS.isEmpty
                    )
                }
                .padding(.vertical, 2)

                HStack {
                    Text("当前字体：\(currentFontLabel)")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("选择其他本机字体…") {
                        showFontPickerSheet = true
                    }
                    .controlSize(.small)
                }

                sliderRow(title: "字号大小", value: $vm.config.fontPoint, range: 12...24, step: 1, unit: "pt")
            } header: {
                Text("字体与字号")
            }

            // 3. Layout
            Section {
                Picker("候选栏排列方向", selection: $vm.config.candidateLayout) {
                    Text("横排单行（推荐）").tag(CandidateListLayout.linear)
                    Text("竖排列表").tag(CandidateListLayout.stacked)
                }
                .pickerStyle(.segmented)

                sliderRow(title: "窗口圆角", value: $vm.config.cornerRadius, range: 0...16, step: 1, unit: "pt")
            } header: {
                Text("排版与圆角")
            }

            // 4. Advanced Appearance (Whole-row clickable disclosure)
            Section {
                ClickableDisclosure(
                    title: "高级外观微调（混搭浅暗皮肤、细调字号与配色）",
                    isExpanded: $showAdvancedAppearance
                ) {
                    VStack(alignment: .leading, spacing: 12) {
                        let sortedSchemes = vm.config.schemes.values.sorted { $0.id < $1.id }
                        HStack(spacing: 14) {
                            Picker("浅色皮肤", selection: $vm.config.lightSchemeID) {
                                ForEach(sortedSchemes) { s in
                                    Text(s.name).tag(s.id)
                                }
                            }
                            Picker("深色皮肤", selection: $vm.config.darkSchemeID) {
                                ForEach(sortedSchemes) { s in
                                    Text(s.name).tag(s.id)
                                }
                            }
                        }

                        Divider()

                        Toggle("拼音内嵌到输入处（单行模式）", isOn: $vm.config.inlinePreedit)
                        Toggle("启用毛玻璃透明背景", isOn: $vm.config.translucency)

                        sliderRow(title: "序号字号", value: $vm.config.labelFontPoint, range: 8...18, step: 1, unit: "pt")
                        sliderRow(title: "注解字号", value: $vm.config.commentFontPoint, range: 10...18, step: 1, unit: "pt")
                        sliderRow(title: "高亮选中块圆角", value: $vm.config.hilitedCornerRadius, range: 0...16, step: 1, unit: "pt")

                        Divider()

                        ClickableDisclosure(
                            title: "自定义当前\(vm.previewDarkMode ? "深色" : "浅色")皮肤颜色",
                            isExpanded: $showCustomColorEditor
                        ) {
                            let editingDark = vm.previewDarkMode
                            let current = editingDark ? vm.config.activeDarkScheme : vm.config.activeLightScheme

                            VStack(spacing: 10) {
                                rimeColorPickerRow(label: "背景色", rimeColor: current.backColor, colorSpace: current.colorSpace) { newCol in
                                    vm.updateSchemeColor(forDark: editingDark) { $0.backColor = newCol; $0.borderColor = newCol }
                                }
                                rimeColorPickerRow(label: "选中高亮底色", rimeColor: current.hilitedCandidateBackColor, colorSpace: current.colorSpace) { newCol in
                                    vm.updateSchemeColor(forDark: editingDark) { $0.hilitedCandidateBackColor = newCol }
                                }
                                rimeColorPickerRow(label: "选中文字颜色", rimeColor: current.hilitedCandidateTextColor, colorSpace: current.colorSpace) { newCol in
                                    vm.updateSchemeColor(forDark: editingDark) { $0.hilitedCandidateTextColor = newCol }
                                }
                                rimeColorPickerRow(label: "普通候选字色", rimeColor: current.candidateTextColor, colorSpace: current.colorSpace) { newCol in
                                    vm.updateSchemeColor(forDark: editingDark) { $0.candidateTextColor = newCol }
                                }
                                if ThemePresets.allBuiltInSchemes[current.id] != nil {
                                    HStack {
                                        Spacer()
                                        Button("恢复默认配色") {
                                            vm.resetActiveSchemeColorsToPreset()
                                        }
                                        .controlSize(.small)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
        .formStyle(.grouped)
        .sheet(isPresented: $showFontPickerSheet) {
            FontPickerSheet(
                fonts: vm.installedFonts,
                selectedPostScript: primaryFontPS
            ) { chosenPS in
                vm.config.fontFace = FontHelper.makeRimeFontFace(primaryPostScript: chosenPS)
                showFontPickerSheet = false
            }
        }
        .sheet(isPresented: $showSkinImportSheet) {
            SkinYAMLImportSheet(defaultDark: vm.previewDarkMode) { yamlText, applyToDark in
                try vm.importCommunitySkinYAML(yamlText, applyToDark: applyToDark)
                showSkinImportSheet = false
            }
        }
    }

    // MARK: - Subviews

    @ViewBuilder
    private func themePairCard(_ pair: ThemePairPreset) -> some View {
        let isSelected = (vm.config.lightSchemeID == pair.light.id && vm.config.darkSchemeID == pair.dark.id)
        let previewScheme = vm.previewDarkMode ? pair.dark : pair.light

        Button {
            withAnimation(.easeInOut(duration: 0.16)) {
                vm.applyThemePair(pair)
            }
        } label: {
            VStack(alignment: .leading, spacing: 7) {
                HStack(spacing: 4) {
                    Text("1 好神奇")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(previewScheme.hilitedCandidateTextColor.swiftUIColor(colorSpace: previewScheme.colorSpace))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(
                            previewScheme.hilitedCandidateBackColor.swiftUIColor(colorSpace: previewScheme.colorSpace),
                            in: RoundedRectangle(cornerRadius: 4, style: .continuous)
                        )
                    Text("2 毫升")
                        .font(.system(size: 11))
                        .foregroundStyle(previewScheme.candidateTextColor.swiftUIColor(colorSpace: previewScheme.colorSpace))
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 7)
                .padding(.vertical, 6)
                .background(
                    previewScheme.backColor.swiftUIColor(colorSpace: previewScheme.colorSpace),
                    in: RoundedRectangle(cornerRadius: 6, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.6)
                )

                HStack {
                    Text(pair.title)
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                    Spacer()
                    if isSelected {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 13))
                            .foregroundStyle(Color.accentColor)
                    }
                }
            }
            .padding(9)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(isSelected ? Color.accentColor.opacity(0.09) : Color.secondary.opacity(0.05))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(isSelected ? Color.accentColor : Color.primary.opacity(0.08), lineWidth: isSelected ? 1.5 : 0.8)
            )
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private func quickFontButton(title: String, subtitle: String, targetPostScript: String, isSelected: Bool) -> some View {
        Button {
            vm.config.fontFace = FontHelper.makeRimeFontFace(primaryPostScript: targetPostScript)
        } label: {
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Text(title)
                        .font(.system(size: 13, weight: .semibold))
                    Spacer()
                    if isSelected {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(Color.accentColor)
                            .font(.caption)
                    }
                }
                Text(subtitle)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(isSelected ? Color.accentColor.opacity(0.11) : Color.secondary.opacity(0.06))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(isSelected ? Color.accentColor : Color.primary.opacity(0.08), lineWidth: isSelected ? 1.4 : 0.8)
            )
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private func sliderRow(title: String, value: Binding<Double>, range: ClosedRange<Double>, step: Double, unit: String) -> some View {
        HStack(spacing: 12) {
            Text(title)
                .frame(width: 110, alignment: .leading)
            Slider(value: value, in: range, step: step)
            Text("\(Int(value.wrappedValue)) \(unit)")
                .font(.system(.caption, design: .monospaced))
                .foregroundStyle(.secondary)
                .frame(width: 44, alignment: .trailing)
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
                .font(.callout)
            Spacer()
            ColorPicker("", selection: Binding<Color>(
                get: { rimeColor.swiftUIColor(colorSpace: colorSpace) },
                set: { newSwiftUIColor in
                    let nsColor = NSColor(newSwiftUIColor)
                    let converted = RimeColor(nsColor: nsColor, colorSpace: colorSpace)
                    onChange(converted)
                }
            ), supportsOpacity: true)
            .labelsHidden()
        }
    }
}

private struct FontPickerSheet: View {
    let fonts: [InstalledFontItem]
    let selectedPostScript: String
    let onSelect: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var searchText: String = ""

    private var filtered: [InstalledFontItem] {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return Array(fonts.prefix(80)) }
        return Array(fonts.filter {
            $0.displayName.localizedCaseInsensitiveContains(q)
                || $0.familyName.localizedCaseInsensitiveContains(q)
                || $0.postScriptName.localizedCaseInsensitiveContains(q)
        }.prefix(80))
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("选择本机字体")
                    .font(.headline)
                Spacer()
                Button("关闭") { dismiss() }
                    .keyboardShortcut(.cancelAction)
            }
            .padding()

            TextField("搜索字体名称（如 霞鹜、苹方、黑体、SF）…", text: $searchText)
                .textFieldStyle(.roundedBorder)
                .padding(.horizontal)
                .padding(.bottom, 10)

            List(filtered) { item in
                Button {
                    onSelect(item.postScriptName)
                } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.displayName)
                                .font(.body)
                            Text(item.postScriptName)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        if item.postScriptName == selectedPostScript {
                            Image(systemName: "checkmark")
                                .foregroundStyle(Color.accentColor)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .listStyle(.inset)
        }
        .frame(width: 420, height: 480)
    }
}

private struct SkinYAMLImportSheet: View {
    let defaultDark: Bool
    let onImport: (String, Bool) throws -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var yamlInput: String = ""
    @State private var applyToDark: Bool = false
    @State private var errorMessage: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("粘贴导入社区皮肤 YAML")
                    .font(.headline)
                Spacer()
                Button("取消") { dismiss() }
                    .keyboardShortcut(.cancelAction)
            }

            Text("在 V2EX、小红书、rime-pifu 或 Squirrel-Designer 复制任意皮肤 YAML 代码粘贴到下方，点击导入即可立刻实时预览：")
                .font(.caption)
                .foregroundStyle(.secondary)

            TextEditor(text: $yamlInput)
                .font(.system(size: 12, design: .monospaced))
                .frame(height: 220)
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(Color.primary.opacity(0.15), lineWidth: 1)
                )

            if let err = errorMessage {
                Text(err)
                    .font(.caption)
                    .foregroundStyle(.red)
            }

            HStack {
                Picker("应用到", selection: $applyToDark) {
                    Text("浅色模式皮肤").tag(false)
                    Text("深色模式皮肤").tag(true)
                }
                .pickerStyle(.segmented)
                .frame(width: 220)

                Spacer()

                Button("从剪贴板粘贴") {
                    if let s = NSPasteboard.general.string(forType: .string) {
                        yamlInput = s
                    }
                }

                Button("导入并预览") {
                    do {
                        try onImport(yamlInput, applyToDark)
                    } catch {
                        errorMessage = error.localizedDescription
                    }
                }
                .buttonStyle(.borderedProminent)
                .disabled(yamlInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(18)
        .frame(width: 520)
        .onAppear {
            applyToDark = defaultDark
        }
    }
}
