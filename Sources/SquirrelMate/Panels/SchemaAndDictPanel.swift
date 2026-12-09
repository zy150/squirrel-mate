import SwiftUI
import AppKit
import SquirrelMateCore

struct SchemaAndDictPanel: View {
    @Bindable var vm: AppViewModel

    private var isDoublePinyinMode: Bool {
        vm.config.isPrimaryDoublePinyin
    }

    var body: some View {
        Form {
            // 1. Environment Health Cards
            Section {
                HStack(spacing: 12) {
                    healthCard(
                        icon: "keyboard.badge.ellipsis",
                        title: "鼠须管引擎",
                        status: vm.diagnosis.squirrelInstalled
                            ? "已安装 v\(vm.diagnosis.squirrelVersion ?? "1.x")"
                            : "未检测到 Squirrel.app",
                        isOK: vm.diagnosis.squirrelInstalled
                    )

                    healthCard(
                        icon: "snowflake",
                        title: "雾凇拼音 (rime-ice)",
                        status: vm.diagnosis.rimeIceInstalled
                            ? "已就绪 (\(vm.diagnosis.rimeIceVersion ?? "最新版"))"
                            : "尚未安装词库",
                        isOK: vm.diagnosis.rimeIceInstalled
                    )

                    healthCard(
                        icon: "brain.head.profile",
                        title: "万象离线语法模型",
                        status: vm.diagnosis.wanxiangGramInstalled
                            ? "已就绪 (\(vm.diagnosis.formattedGramSize))"
                            : "未部署 .gram 模型",
                        isOK: vm.diagnosis.wanxiangGramInstalled
                    )
                }
                .padding(.vertical, 4)

                if !vm.diagnosis.squirrelInstalled {
                    HStack {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                        Text("尚未在 /Library/Input Methods 检测到鼠须管。可通过 Homebrew 一键安装或前往官网下载。")
                            .font(.caption)
                        Spacer()
                        Button("复制 brew 安装命令") {
                            NSPasteboard.general.clearContents()
                            NSPasteboard.general.setString("brew install --cask squirrel", forType: .string)
                            vm.showToast("已复制：brew install --cask squirrel")
                        }
                        .controlSize(.small)
                        Link("打开 rime.im", destination: URL(string: "https://rime.im")!)
                            .font(.caption.weight(.semibold))
                    }
                }
            } header: {
                Text("环境健康诊断")
            }

            // 2. Primary Input Schema Selector (Full Pinyin vs Double Pinyin)
            Section {
                Picker("输入模式大类", selection: Binding(
                    get: { isDoublePinyinMode ? 1 : 0 },
                    set: { newMode in
                        if newMode == 0 {
                            vm.config.primarySchemaID = vm.diagnosis.rimeIceInstalled ? "rime_ice" : "luna_pinyin_simp"
                        } else if !vm.config.isPrimaryDoublePinyin {
                            vm.config.primarySchemaID = "double_pinyin_flypy"
                        }
                    }
                )) {
                    Text("全拼输入（推荐：雾凇拼音）").tag(0)
                    Text("双拼输入（小鹤 / 自然码 / 微软 / 搜狗等）").tag(1)
                }
                .pickerStyle(.segmented)

                if !isDoublePinyinMode {
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("当前主方案：\(RimeSchemaCatalog.descriptor(for: vm.config.primarySchemaID).name)")
                                .font(.body.weight(.medium))
                            Text("保存后将锁定为 schema_list 第一顺位，彻底避免误按快捷键跌入双拼或繁体。")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text(vm.config.primarySchemaID)
                            .font(.system(.caption, design: .monospaced))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(Color.accentColor.opacity(0.14), in: Capsule())
                    }
                } else {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("选择您的双拼键位方案：")
                            .font(.subheadline.weight(.medium))

                        LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                            ForEach(RimeSchemaCatalog.doublePinyinSchemas) { schema in
                                let selected = vm.config.primarySchemaID == schema.id
                                Button {
                                    vm.config.primarySchemaID = schema.id
                                } label: {
                                    HStack(spacing: 8) {
                                        Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                                            .foregroundStyle(selected ? Color.accentColor : .secondary)
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(schema.name)
                                                .font(.system(size: 13, weight: .semibold))
                                                .foregroundStyle(.primary)
                                            Text(schema.subtitle)
                                                .font(.system(size: 10.5))
                                                .foregroundStyle(.secondary)
                                                .lineLimit(1)
                                        }
                                        Spacer(minLength: 0)
                                    }
                                    .padding(9)
                                    .background(
                                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                                            .fill(selected ? Color.accentColor.opacity(0.12) : Color.secondary.opacity(0.06))
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                                            .strokeBorder(selected ? Color.accentColor : Color.clear, lineWidth: 1.2)
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    .padding(.vertical, 4)

                    Toggle("同步适配英文派生 (melt_eng) 与部件拆字 (radical_pinyin) 双拼编码（强烈推荐）", isOn: $vm.config.syncDoublePinyinAuxSchemas)
                    Toggle("输入框保留双拼原始两码（不展开为全拼 preedit_format）", isOn: $vm.config.keepRawDoublePinyinPreedit)
                }

                DisclosureGroup("附加副方案（按 F4 / Ctrl+` 方案选单可临时切换）") {
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(RimeSchemaCatalog.allSelectableSchemas.filter { $0.id != vm.config.primarySchemaID }) { item in
                            Toggle(isOn: Binding(
                                get: { vm.config.secondarySchemaIDs.contains(item.id) },
                                set: { on in
                                    if on {
                                        if !vm.config.secondarySchemaIDs.contains(item.id) {
                                            vm.config.secondarySchemaIDs.append(item.id)
                                        }
                                    } else {
                                        vm.config.secondarySchemaIDs.removeAll { $0 == item.id }
                                    }
                                }
                            )) {
                                HStack {
                                    Text(item.name)
                                    Text("(\(item.id))")
                                        .font(.system(.caption, design: .monospaced))
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                    .padding(.top, 6)
                }
            } header: {
                Text("主输入方案与全/双拼切换")
            }

            // 3. 1-Click Rime-Ice Installer / Updater
            Section {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("雾凇拼音词库 (iDvel/rime-ice)")
                                .font(.headline)
                            Text("自动在部署前创建全量快照，100% 保留您原有的 installation.yaml、user.yaml、所有 *.userdb 个人词频与自定义短语。")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                    }

                    Picker("下载镜像源", selection: $vm.rimeIceSource) {
                        ForEach(RimeIceDownloadSource.allCases) { src in
                            Text(src.title).tag(src)
                        }
                    }

                    if vm.rimeIceSource == .customMirror {
                        TextField("输入 full.zip 下载直链", text: $vm.rimeIceCustomURL)
                            .textFieldStyle(.roundedBorder)
                            .font(.system(.caption, design: .monospaced))
                    }

                    Toggle("保留现有个性化皮肤与习惯补丁 (*.custom.yaml · 推荐)", isOn: $vm.preserveCustomOnInstall)
                        .font(.subheadline)

                    if vm.isInstallingRimeIce {
                        VStack(alignment: .leading, spacing: 6) {
                            if let frac = vm.rimeIceProgress?.fractionCompleted {
                                ProgressView(value: frac)
                            } else {
                                ProgressView()
                                    .controlSize(.small)
                            }
                            HStack {
                                Text(vm.rimeIceStatusMessage ?? "正在处理...")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                Spacer()
                                Button("取消下载", role: .destructive) {
                                    vm.cancelRimeIceDownload()
                                }
                                .controlSize(.small)
                            }
                        }
                    } else {
                        HStack(spacing: 10) {
                            Button {
                                Task { await vm.downloadAndInstallRimeIce() }
                            } label: {
                                Label(
                                    vm.diagnosis.rimeIceInstalled ? "一键在线更新雾凇词库" : "一键在线下载并部署雾凇拼音",
                                    systemImage: "arrow.down.circle.fill"
                                )
                            }
                            .buttonStyle(.borderedProminent)

                            Button {
                                vm.importLocalRimeIceZip()
                            } label: {
                                Label("导入本地 full.zip...", systemImage: "doc.zipper")
                            }
                        }

                        if let msg = vm.rimeIceStatusMessage {
                            Text(msg)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .padding(.vertical, 4)
            } header: {
                Text("一键部署 / 更新雾凇拼音词库")
            }

            // 4. 1-Click Wanxiang Offline Grammar Model
            Section {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: "lock.shield.fill")
                            .font(.title3)
                            .foregroundStyle(.green)
                        VStack(alignment: .leading, spacing: 3) {
                            Text("万象离线中文语法大模型 (wanxiang-lts-zh-hans.gram)")
                                .font(.headline)
                            Text("约 364 MB 纯本地只读 N-gram 语言统计模型，在本地计算上下文词语搭配概率，大幅提升整句盲打准确率。100% 离线运行，绝不联网上传任何击键隐私。")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }

                    Toggle(isOn: $vm.config.enableWanxiangGrammar) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("为当前主方案启用万象离线语法模型重排")
                                .font(.body.weight(.medium))
                            Text(vm.diagnosis.wanxiangGramInstalled
                                 ? "已检测到本地语法文件 (\(vm.diagnosis.formattedGramSize))，开启后长句准确率显著提升"
                                 : "提示：当前目录尚未检测到 .gram 文件，请先通过下方按钮下载或本地导入")
                                .font(.caption)
                                .foregroundStyle(vm.diagnosis.wanxiangGramInstalled ? Color.secondary : Color.orange)
                        }
                    }

                    Divider()

                    Picker("模型下载源", selection: $vm.wanxiangSource) {
                        ForEach(WanxiangDownloadSource.allCases) { src in
                            Text(src.title).tag(src)
                        }
                    }

                    if vm.wanxiangSource == .customMirror {
                        TextField("输入 .gram 下载直链", text: $vm.wanxiangCustomURL)
                            .textFieldStyle(.roundedBorder)
                            .font(.system(.caption, design: .monospaced))
                    }

                    if vm.isInstallingWanxiang {
                        VStack(alignment: .leading, spacing: 6) {
                            if let frac = vm.wanxiangProgress?.fractionCompleted {
                                ProgressView(value: frac)
                            } else {
                                ProgressView()
                                    .controlSize(.small)
                            }
                            HStack {
                                Text(vm.wanxiangStatusMessage ?? "正在下载语法模型...")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                Spacer()
                                Button("取消下载", role: .destructive) {
                                    vm.cancelWanxiangDownload()
                                }
                                .controlSize(.small)
                            }
                        }
                    } else {
                        HStack(spacing: 10) {
                            Button {
                                Task { await vm.downloadAndInstallWanxiangGram() }
                            } label: {
                                Label(
                                    vm.diagnosis.wanxiangGramInstalled ? "重新下载 / 更新语法模型" : "一键下载万象语法模型 (~364MB)",
                                    systemImage: "icloud.and.arrow.down.fill"
                                )
                            }
                            .buttonStyle(.borderedProminent)

                            Button {
                                vm.importLocalWanxiangGram()
                            } label: {
                                Label("导入本地 .gram 文件...", systemImage: "folder.badge.plus")
                            }
                        }

                        if let msg = vm.wanxiangStatusMessage {
                            Text(msg)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .padding(.vertical, 4)
            } header: {
                Text("离线整句大脑：万象语法大模型")
            }
        }
        .formStyle(.grouped)
    }

    @ViewBuilder
    private func healthCard(icon: String, title: String, status: String, isOK: Bool) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(isOK ? Color.accentColor : Color.orange)
                .frame(width: 32, height: 32)
                .background((isOK ? Color.accentColor : Color.orange).opacity(0.12), in: RoundedRectangle(cornerRadius: 8))

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 12, weight: .semibold))
                HStack(spacing: 4) {
                    Circle()
                        .fill(isOK ? Color.green : Color.orange)
                        .frame(width: 6.5, height: 6.5)
                    Text(status)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(10)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.secondary.opacity(0.06))
        )
    }
}
