import SwiftUI

/// A macOS-friendly disclosure row where clicking ANYWHERE on the header text/row toggles expansion.
struct ClickableDisclosure<Content: View>: View {
    let title: String
    var badge: String? = nil
    var badgeAccent: Bool = false
    @Binding var isExpanded: Bool
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(.easeInOut(duration: 0.16)) {
                    isExpanded.toggle()
                }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .rotationEffect(.degrees(isExpanded ? 90 : 0))
                        .frame(width: 14)

                    Text(title)
                        .font(.body.weight(.medium))
                        .foregroundStyle(.primary)

                    Spacer()

                    if let badge {
                        Text(badge)
                            .font(.caption)
                            .foregroundStyle(badgeAccent ? Color.accentColor : Color.secondary)
                    }
                }
                .padding(.vertical, 4)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if isExpanded {
                content()
                    .padding(.top, 10)
            }
        }
    }
}

/// Compact "?" icon that opens a plain-Chinese popover explanation on click, keeping the UI clean.
struct InfoHintButton: View {
    let title: String
    let message: String
    @State private var isPresented: Bool = false

    var body: some View {
        Button {
            isPresented.toggle()
        } label: {
            Image(systemName: "questionmark.circle")
                .font(.system(size: 13))
                .foregroundStyle(.secondary)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .help("点击查看说明")
        .popover(isPresented: $isPresented, arrowEdge: .bottom) {
            VStack(alignment: .leading, spacing: 6) {
                Text(title)
                    .font(.headline)
                Text(message)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(14)
            .frame(width: 300)
        }
    }
}

/// One-time 3-step quick guide shown on first launch (can be dismissed forever).
struct BeginnerOnboardingBanner: View {
    let onDismiss: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label("第一次用鼠须管？3 步就能调顺手", systemImage: "sparkles")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.accentColor)
                Spacer()
                Button("知道了") {
                    onDismiss()
                }
                .controlSize(.small)
            }

            HStack(spacing: 14) {
                stepItem(num: "1", text: "选好「全拼」并一键安装词库")
                stepItem(num: "2", text: "去「外观皮肤」挑一个喜欢的皮肤和字体")
                stepItem(num: "3", text: "点右下角「保存并生效」立即开始打字")
            }
        }
        .padding(12)
        .background(Color.accentColor.opacity(0.08), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(Color.accentColor.opacity(0.20), lineWidth: 0.8)
        )
    }

    private func stepItem(num: String, text: String) -> some View {
        HStack(spacing: 6) {
            Text(num)
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 18, height: 18)
                .background(Color.accentColor, in: Circle())
            Text(text)
                .font(.caption)
                .foregroundStyle(.primary)
        }
    }
}

// MARK: - Interactive Typing Tips Card ("换一批")

struct TypingTip: Identifiable, Hashable {
    let id = UUID()
    let trigger: String
    let title: String
    let detail: String

    static let catalog: [TypingTip] = [
        TypingTip(trigger: "sj", title: "快速打当前时间", detail: "直接输入 sj，候选词里会出 19:30 等格式。"),
        TypingTip(trigger: "rq", title: "快速打今天日期", detail: "直接输入 rq，立刻出 2026-12-11 / 二〇二六年等。"),
        TypingTip(trigger: "nl", title: "查看今天农历", detail: "输入 nl 出今天农历；输入 N20261211 可查任意公历转农历。"),
        TypingTip(trigger: "cC125*8", title: "内置计算器", detail: "以 cC 开头输入算式（如 cC(12+8)*5），直接出计算结果。"),
        TypingTip(trigger: "R1234.5", title: "数字转大写金额", detail: "以大写 R 开头输入数字，自动出“壹仟贰佰叁拾肆元伍角”。"),
        TypingTip(trigger: "uUhuohuo", title: "生僻字拆字反查", detail: "遇到不认识的字，打 uU + 偏旁读音（如 uUhuohuo 出“炎”并标拼音）。"),
        TypingTip(trigger: "[  或  ]", title: "以词定字", detail: "打出一个词组后，按 [ 直接取第一个字，按 ] 取最后一个字。"),
        TypingTip(trigger: "vjt / vsx", title: "快速打特殊符号", detail: "输入 vjt 出各种箭头（→↑↓），输入 vsx 出数学符号（±×÷≠）。"),
        TypingTip(trigger: "F4 / Ctrl+~", title: "简繁与 Emoji 开关", detail: "打字时按 F4 或 Control + ~，可随时切换简体/繁体、开关 Emoji。"),
        TypingTip(trigger: "kaixin", title: "打字自带 Emoji", detail: "默认开启表情提示，打开心、加油、狗头等词时候选会自动带 😄。"),
        TypingTip(trigger: "Shift", title: "丝滑切换中英文", detail: "打拼音到一半发现想输英文，直接按一下 Shift 即可把字母上屏并切英文。"),
        TypingTip(trigger: "wq / yx", title: "自定义短语置顶", detail: "在上方「我的自定义词条」把常用邮箱/地址设成 2 个字母缩写，一秒打出。")
    ]
}

struct TypingTipsCard: View {
    @State private var batchIndex: Int = 0
    private let pageSize = 3

    private var currentTips: [TypingTip] {
        let all = TypingTip.catalog
        let start = (batchIndex * pageSize) % all.count
        var result: [TypingTip] = []
        for offset in 0..<pageSize {
            result.append(all[(start + offset) % all.count])
        }
        return result
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("鼠须管隐藏小技巧", systemImage: "lightbulb.fill")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.orange)
                Spacer()
                Button {
                    withAnimation(.easeInOut(duration: 0.16)) {
                        batchIndex += 1
                    }
                } label: {
                    Label("换一批", systemImage: "arrow.triangle.2.circlepath")
                        .font(.caption.weight(.medium))
                }
                .controlSize(.small)
            }

            HStack(spacing: 10) {
                ForEach(currentTips) { tip in
                    VStack(alignment: .leading, spacing: 5) {
                        Text(tip.trigger)
                            .font(.system(size: 11.5, weight: .semibold, design: .monospaced))
                            .foregroundStyle(Color.accentColor)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Color.accentColor.opacity(0.12), in: RoundedRectangle(cornerRadius: 5, style: .continuous))
                        Text(tip.title)
                            .font(.system(size: 12.5, weight: .semibold))
                        Text(tip.detail)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .topLeading)
                    .background(Color.secondary.opacity(0.05), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                }
            }
        }
        .padding(.vertical, 4)
    }
}
