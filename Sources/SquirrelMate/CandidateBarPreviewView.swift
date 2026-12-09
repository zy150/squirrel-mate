import SwiftUI
import AppKit
import SquirrelMateCore

struct CandidateBarPreviewView: View {
    @Bindable var vm: AppViewModel

    private var scheme: RimeColorScheme {
        vm.activePreviewScheme
    }

    private var visibleCandidates: [String] {
        let count = min(max(vm.config.pageSize, 4), 9)
        let pool = vm.previewCandidates
        if pool.count >= count {
            return Array(pool.prefix(count))
        }
        return pool
    }

    private var candidateFont: Font {
        Font(FontHelper.resolveNSFont(rimeFontFace: vm.config.fontFace, size: CGFloat(vm.config.fontPoint)))
    }

    private var labelFont: Font {
        Font(FontHelper.resolveNSFont(rimeFontFace: vm.config.fontFace, size: CGFloat(vm.config.labelFontPoint)))
    }

    private var preeditFont: Font {
        Font(FontHelper.resolveNSFont(rimeFontFace: vm.config.fontFace, size: max(12, CGFloat(vm.config.fontPoint) - 2)))
    }

    var body: some View {
        VStack(spacing: 0) {
            // Top Control Strip
            HStack(spacing: 10) {
                Label("实时候选栏预览", systemImage: "eye.fill")
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(.secondary)

                Text(scheme.name)
                    .font(.system(size: 11, weight: .medium))
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(.quaternary, in: Capsule())

                if !vm.previewCollapsed {
                    Divider().frame(height: 14)

                    HStack(spacing: 4) {
                        ForEach(PreviewTestPreset.all) { preset in
                            Button {
                                vm.previewPreedit = preset.preedit
                                vm.previewCandidates = preset.candidates
                            } label: {
                                Text(preset.label)
                                    .font(.system(size: 11, weight: vm.previewPreedit == preset.preedit ? .semibold : .regular))
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 2.5)
                                    .background(
                                        vm.previewPreedit == preset.preedit
                                            ? Color.accentColor.opacity(0.18)
                                            : Color.secondary.opacity(0.08),
                                        in: Capsule()
                                    )
                            }
                            .buttonStyle(.plain)
                        }
                    }

                    TextField("测试拼音", text: $vm.previewPreedit)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 11, design: .monospaced))
                        .frame(width: 115)
                }

                Spacer()

                // Light / Dark Preview Toggle
                HStack(spacing: 2) {
                    Button {
                        withAnimation(.easeInOut(duration: 0.18)) { vm.previewDarkMode = false }
                    } label: {
                        Label("浅色", systemImage: "sun.max.fill")
                            .font(.system(size: 11.5, weight: !vm.previewDarkMode ? .semibold : .regular))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3.5)
                            .background(!vm.previewDarkMode ? Color.accentColor.opacity(0.18) : Color.clear, in: Capsule())
                    }
                    .buttonStyle(.plain)

                    Button {
                        withAnimation(.easeInOut(duration: 0.18)) { vm.previewDarkMode = true }
                    } label: {
                        Label("深色", systemImage: "moon.stars.fill")
                            .font(.system(size: 11.5, weight: vm.previewDarkMode ? .semibold : .regular))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3.5)
                            .background(vm.previewDarkMode ? Color.accentColor.opacity(0.22) : Color.clear, in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
                .padding(2)
                .background(.quaternary.opacity(0.6), in: Capsule())

                Button {
                    withAnimation(.spring(duration: 0.22)) {
                        vm.previewCollapsed.toggle()
                    }
                } label: {
                    Image(systemName: vm.previewCollapsed ? "chevron.down" : "chevron.up")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 24, height: 24)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(vm.previewCollapsed ? "展开实时候选栏预览" : "收起紧凑预览条")
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 8)
            .background(.bar)

            if !vm.previewCollapsed {
                // Wallpaper Stage Canvas
                ZStack {
                    wallpaperBackdrop

                    VStack(alignment: .leading, spacing: 8) {
                        if vm.config.inlinePreedit {
                            // Simulated host app text field with inline preedit at cursor
                            HStack(spacing: 0) {
                                Text("正在输入：")
                                    .font(.system(size: 12))
                                    .foregroundStyle(vm.previewDarkMode ? Color.white.opacity(0.55) : Color.black.opacity(0.5))
                                Text(vm.previewPreedit)
                                    .font(.system(size: 13, weight: .medium, design: .monospaced))
                                    .underline(true, color: vm.previewDarkMode ? .white.opacity(0.7) : .black.opacity(0.7))
                                    .foregroundStyle(vm.previewDarkMode ? .white : .black)
                                Rectangle()
                                    .fill(Color.accentColor)
                                    .frame(width: 1.5, height: 15)
                                    .padding(.leading, 1)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 5)
                            .background(
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .fill(vm.previewDarkMode ? Color.black.opacity(0.45) : Color.white.opacity(0.78))
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 6, style: .continuous)
                                    .strokeBorder(vm.previewDarkMode ? Color.white.opacity(0.14) : Color.black.opacity(0.1), lineWidth: 0.8)
                            )
                        }

                        // Authentic Squirrel Floating Candidate Window
                        squirrelCandidateWindow
                    }
                    .padding(.horizontal, 20)
                    .padding(.vertical, 14)
                    .frame(maxWidth: .infinity, alignment: .center)
                }
                .frame(minHeight: vm.config.candidateLayout == .stacked ? 215 : 132)
                .clipped()
            }

            Divider()
        }
    }

    private var wallpaperBackdrop: some View {
        LinearGradient(
            colors: vm.previewDarkMode
                ? [
                    Color(red: 0.08, green: 0.10, blue: 0.16),
                    Color(red: 0.14, green: 0.13, blue: 0.22),
                    Color(red: 0.09, green: 0.15, blue: 0.19)
                ]
                : [
                    Color(red: 0.88, green: 0.93, blue: 0.98),
                    Color(red: 0.93, green: 0.91, blue: 0.97),
                    Color(red: 0.87, green: 0.95, blue: 0.93)
                ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    private var squirrelCandidateWindow: some View {
        let cs = scheme.colorSpace
        let outerRadius = CGFloat(vm.config.cornerRadius)
        let innerRadius = CGFloat(vm.config.hilitedCornerRadius)
        let windowAlpha = scheme.alpha ?? 1.0
        let bgColor = scheme.backColor.swiftUIColor(colorSpace: cs)
        let strokeColor = (scheme.borderColor ?? scheme.backColor).swiftUIColor(colorSpace: cs)

        return VStack(alignment: .leading, spacing: CGFloat(max(2, vm.config.spacing - 2))) {
            if !vm.config.inlinePreedit {
                Text(vm.previewPreedit)
                    .font(preeditFont)
                    .foregroundStyle(scheme.hilitedTextColor.swiftUIColor(colorSpace: cs))
                    .padding(.horizontal, 8)
                    .padding(.top, 3)
            }

            if vm.config.candidateLayout == .linear {
                HStack(spacing: 4) {
                    ForEach(Array(visibleCandidates.enumerated()), id: \.offset) { idx, word in
                        candidateCell(index: idx + 1, word: word, isHighlighted: idx == 0, innerRadius: innerRadius, colorSpace: cs)
                    }
                    if vm.config.memorizeSize {
                        Spacer(minLength: 26)
                    }
                }
            } else {
                VStack(alignment: .leading, spacing: CGFloat(max(1, vm.config.lineSpacing))) {
                    ForEach(Array(visibleCandidates.enumerated()), id: \.offset) { idx, word in
                        candidateCell(index: idx + 1, word: word, isHighlighted: idx == 0, innerRadius: innerRadius, colorSpace: cs)
                            .frame(minWidth: vm.config.memorizeSize ? 180 : 120, alignment: .leading)
                    }
                }
            }
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 5)
        .background {
            ZStack {
                if vm.config.translucency {
                    RoundedRectangle(cornerRadius: outerRadius, style: .continuous)
                        .fill(vm.previewDarkMode ? .ultraThinMaterial : .regularMaterial)
                }
                RoundedRectangle(cornerRadius: outerRadius, style: .continuous)
                    .fill(bgColor.opacity(vm.config.translucency ? min(windowAlpha, 0.92) : windowAlpha))
            }
        }
        .overlay(
            RoundedRectangle(cornerRadius: outerRadius, style: .continuous)
                .strokeBorder(strokeColor.opacity(0.85), lineWidth: 1)
        )
        .shadow(
            color: Color.black.opacity(vm.previewDarkMode ? 0.42 : 0.16),
            radius: 12,
            x: 0,
            y: 5
        )
    }

    @ViewBuilder
    private func candidateCell(
        index: Int,
        word: String,
        isHighlighted: Bool,
        innerRadius: CGFloat,
        colorSpace: RimeColorSpace
    ) -> some View {
        let labelCol = isHighlighted
            ? scheme.hilitedCandidateLabelColor.swiftUIColor(colorSpace: colorSpace)
            : scheme.labelColor.swiftUIColor(colorSpace: colorSpace)
        let textCol = isHighlighted
            ? scheme.hilitedCandidateTextColor.swiftUIColor(colorSpace: colorSpace)
            : scheme.candidateTextColor.swiftUIColor(colorSpace: colorSpace)
        let backCol = isHighlighted
            ? scheme.hilitedCandidateBackColor.swiftUIColor(colorSpace: colorSpace)
            : Color.clear

        HStack(alignment: .firstTextBaseline, spacing: 3.5) {
            Text("\(index)")
                .font(labelFont)
                .foregroundStyle(labelCol)
            Text(word)
                .font(candidateFont)
                .foregroundStyle(textCol)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(
            RoundedRectangle(cornerRadius: innerRadius, style: .continuous)
                .fill(backCol)
        )
    }
}
