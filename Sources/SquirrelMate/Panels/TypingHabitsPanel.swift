import SwiftUI
import SquirrelMateCore

struct TypingHabitsPanel: View {
    @Bindable var vm: AppViewModel

    var body: some View {
        Form {
            // 1. Candidate Count, Dynamic Width & Key Switching
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text("每页候选词个数 (menu/page_size)")
                            .font(.body.weight(.medium))
                        Spacer()
                        Text("当前：\(vm.config.pageSize) 个")
                            .font(.system(.subheadline, design: .monospaced))
                            .foregroundStyle(Color.accentColor)
                    }

                    Picker("每页候选词数量", selection: $vm.config.pageSize) {
                        Text("4 极简").tag(4)
                        Text("5 经典").tag(5)
                        Text("6 适中").tag(6)
                        Text("7 黄金推荐").tag(7)
                        Text("8 宽屏").tag(8)
                        Text("9 满载").tag(9)
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()

                    Text("提示：5 个框体紧凑，7 个大幅减少翻页频率，9 个单页信息量最大（上方预览栏已实时同步数量）。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 4)

                Picker("候选窗口宽度策略 (memorize_size)", selection: $vm.config.memorizeSize) {
                    Text("跟随候选词长短自然伸缩（紧凑不留空白 · 横排强烈推荐）").tag(false)
                    Text("贴近屏幕边缘时记忆最大宽度（减少贴边打字时的窗口跳动）").tag(true)
                }

                Picker("左 Shift 键中英切换行为", selection: $vm.config.leftShiftBehavior) {
                    ForEach(ShiftSwitchBehavior.allCases) { behavior in
                        Text(behavior.title).tag(behavior)
                    }
                }

                Toggle(isOn: $vm.config.enableCommaPeriodPaging) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("同时启用逗号 ( , ) 与句号 ( . ) 翻页")
                        Text("默认已支持减号 ( - ) / 等号 ( = ) 翻页；开启后与传统拼音输入法习惯一致。")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                Toggle(isOn: $vm.config.enableWanxiangGrammar) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("启用万象离线语法大模型上下文整句重排")
                        Text(vm.diagnosis.wanxiangGramInstalled
                             ? "已安装本地模型 (\(vm.diagnosis.formattedGramSize))，显著减少长句选词翻页"
                             : "需先在「词库与方案」页面一键下载或导入 wanxiang-lts-zh-hans.gram（100% 本地离线）")
                            .font(.caption)
                            .foregroundStyle(vm.diagnosis.wanxiangGramInstalled ? Color.secondary : Color.orange)
                    }
                }
            } header: {
                Text("候选栏与按键习惯")
            }

            // 2. Fuzzy Pinyin (8 Bidirectional Groups)
            Section {
                if vm.config.isPrimaryDoublePinyin {
                    HStack(spacing: 8) {
                        Image(systemName: "info.circle.fill")
                            .foregroundStyle(.blue)
                        Text("当前主方案为双拼模式（\(vm.config.primarySchemaID)）。以下全拼模糊音与拼写纠错规则将写入雾凇全拼补丁 rime_ice.custom.yaml 备用。")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }

                HStack {
                    Text("按需开启容易混淆的声母或前后鼻音（双向成对生效）：")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("全开平翘舌") {
                        vm.config.enabledFuzzyGroups.formUnion([.zh_z, .ch_c, .sh_s])
                    }
                    .controlSize(.small)
                    Button("全开前后鼻音") {
                        vm.config.enabledFuzzyGroups.formUnion([.an_ang, .en_eng, .in_ing])
                    }
                    .controlSize(.small)
                    Button("全部关闭") {
                        vm.config.enabledFuzzyGroups.removeAll()
                    }
                    .controlSize(.small)
                }

                ForEach(FuzzyPinyinGroup.allCases) { group in
                    Toggle(isOn: Binding(
                        get: { vm.config.enabledFuzzyGroups.contains(group) },
                        set: { on in
                            if on { vm.config.enabledFuzzyGroups.insert(group) }
                            else { vm.config.enabledFuzzyGroups.remove(group) }
                        }
                    )) {
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 6) {
                                Text(group.title)
                                    .font(.body.weight(.medium))
                                Text(group.isInitialConsonant ? "声母" : "韵母")
                                    .font(.system(size: 10, weight: .medium))
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 1)
                                    .background(.quaternary, in: Capsule())
                            }
                            Text(group.exampleText)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            } header: {
                Text("模糊音辅助（共 8 组声母 / 前后鼻音）")
            }

            // 3. Typo Auto-Correction
            Section {
                ForEach(BuiltInTypoGroup.allCases) { group in
                    Toggle(isOn: Binding(
                        get: { vm.config.enabledBuiltInTypoGroups.contains(group) },
                        set: { on in
                            if on { vm.config.enabledBuiltInTypoGroups.insert(group) }
                            else { vm.config.enabledBuiltInTypoGroups.remove(group) }
                        }
                    )) {
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 6) {
                                Text(group.title)
                                    .font(.body.weight(.medium))
                                Text("雾凇内置安全纠错")
                                    .font(.system(size: 10, weight: .medium))
                                    .foregroundStyle(.green)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 1)
                                    .background(Color.green.opacity(0.12), in: Capsule())
                            }
                            Text(group.exampleText)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                ForEach(ExtendedTypoGroup.allCases) { group in
                    Toggle(isOn: Binding(
                        get: { vm.config.enabledExtendedTypoGroups.contains(group) },
                        set: { on in
                            if on { vm.config.enabledExtendedTypoGroups.insert(group) }
                            else { vm.config.enabledExtendedTypoGroups.remove(group) }
                        }
                    )) {
                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 6) {
                                Text(group.title)
                                    .font(.body.weight(.medium))
                                Text("进阶扩展容错")
                                    .font(.system(size: 10, weight: .medium))
                                    .foregroundStyle(.orange)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 1)
                                    .background(Color.orange.opacity(0.12), in: Capsule())
                            }
                            Text(group.exampleText)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            } header: {
                Text("高速盲打手滑自动纠错 (speller/algebra)")
            }
        }
        .formStyle(.grouped)
    }
}
