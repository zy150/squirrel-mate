import SwiftUI
import SquirrelMateCore

struct TypingHabitsPanel: View {
    @Bindable var vm: AppViewModel
    @State private var showFuzzyPinyin: Bool = false
    @State private var showTypoCorrection: Bool = false

    var body: some View {
        Form {
            // 1. Core Everyday Habits
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("每页显示候选词数量")
                            .font(.body.weight(.medium))
                        Spacer()
                        Text("\(vm.config.pageSize) 个")
                            .font(.callout.weight(.semibold))
                            .foregroundStyle(Color.accentColor)
                    }

                    Picker("每页候选词数量", selection: $vm.config.pageSize) {
                        ForEach(4...9, id: \.self) { count in
                            Text("\(count) 个").tag(count)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                }
                .padding(.vertical, 2)

                Toggle(isOn: Binding(
                    get: { !vm.config.memorizeSize },
                    set: { vm.config.memorizeSize = !$0 }
                )) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("候选框宽度跟随内容自动伸缩")
                        Text("开启后像苹果/微信输入法一样紧凑贴合，不留多余空白。")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                Toggle(isOn: $vm.config.enableCommaPeriodPaging) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("使用逗号 ( , ) 和句号 ( . ) 翻页")
                        Text("除默认的减号 ( - ) / 等号 ( = ) 外，额外支持逗号句号翻页。")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                Picker("左 Shift 键切换中英文", selection: $vm.config.leftShiftBehavior) {
                    ForEach(ShiftSwitchBehavior.allCases) { behavior in
                        Text(behavior.title).tag(behavior)
                    }
                }

                Toggle(isOn: $vm.config.enableWanxiangGrammar) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("启用离线语法模型提升长句准确率")
                        Text(vm.diagnosis.wanxiangGramInstalled
                             ? "已安装本地模型，连打整句更准确"
                             : "需先在「快速开始」页面下载离线语法模型")
                            .font(.caption)
                            .foregroundStyle(vm.diagnosis.wanxiangGramInstalled ? Color.secondary : Color.orange)
                    }
                }
            } header: {
                Text("常用设置")
            }

            // 2. Fuzzy Pinyin (Whole-row clickable disclosure)
            Section {
                ClickableDisclosure(
                    title: "模糊音设置（平翘舌 / 前后鼻音）",
                    badge: vm.config.enabledFuzzyGroups.isEmpty ? "未开启" : "已开 \(vm.config.enabledFuzzyGroups.count) 项",
                    badgeAccent: !vm.config.enabledFuzzyGroups.isEmpty,
                    isExpanded: $showFuzzyPinyin
                ) {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("只勾选你平时容易读混的音即可，开太多会增加干扰候选词。")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Spacer()
                            if !vm.config.enabledFuzzyGroups.isEmpty {
                                Button("全部关闭") {
                                    vm.config.enabledFuzzyGroups.removeAll()
                                }
                                .controlSize(.small)
                            }
                        }

                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                            ForEach(FuzzyPinyinGroup.allCases) { group in
                                fuzzyRow(group)
                            }
                        }
                    }
                }
            }

            // 3. Typo Correction (Whole-row clickable disclosure)
            Section {
                ClickableDisclosure(
                    title: "手滑按反纠错（如 hao 按成 hoa）",
                    badge: vm.config.enabledExtendedTypoGroups.isEmpty ? "默认" : "已开 \(vm.config.enabledExtendedTypoGroups.count) 项",
                    badgeAccent: !vm.config.enabledExtendedTypoGroups.isEmpty,
                    isExpanded: $showTypoCorrection
                ) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("打字太快左右手按反字母时，自动纠正为正确拼音：")
                            .font(.caption)
                            .foregroundStyle(.secondary)

                        ForEach(ExtendedTypoGroup.allCases) { group in
                            typoRow(group)
                        }
                    }
                }
            }
        }
        .formStyle(.grouped)
    }

    @ViewBuilder
    private func fuzzyRow(_ group: FuzzyPinyinGroup) -> some View {
        let isOn = vm.config.enabledFuzzyGroups.contains(group)
        Toggle(isOn: Binding(
            get: { isOn },
            set: { enabled in
                if enabled {
                    vm.config.enabledFuzzyGroups.insert(group)
                } else {
                    vm.config.enabledFuzzyGroups.remove(group)
                }
            }
        )) {
            VStack(alignment: .leading, spacing: 1) {
                Text(group.title)
                    .font(.system(size: 13, weight: .medium))
                Text(group.exampleText)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .toggleStyle(.checkbox)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(7)
        .background(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(isOn ? Color.accentColor.opacity(0.08) : Color.secondary.opacity(0.04))
        )
    }

    @ViewBuilder
    private func typoRow(_ group: ExtendedTypoGroup) -> some View {
        let isOn = vm.config.enabledExtendedTypoGroups.contains(group)
        Toggle(isOn: Binding(
            get: { isOn },
            set: { enabled in
                if enabled {
                    vm.config.enabledExtendedTypoGroups.insert(group)
                } else {
                    vm.config.enabledExtendedTypoGroups.remove(group)
                }
            }
        )) {
            VStack(alignment: .leading, spacing: 1) {
                Text(group.title)
                    .font(.system(size: 13, weight: .medium))
                Text(group.exampleText)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .toggleStyle(.checkbox)
    }
}
