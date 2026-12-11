import SwiftUI
import AppKit
import SquirrelMateCore

struct SchemaAndDictPanel: View {
    @Bindable var vm: AppViewModel
    @State private var showDownloadAdvanced: Bool = false
    @State private var showCustomPhrases: Bool = false
    @State private var showUninstallDictConfirm: Bool = false
    @State private var showUninstallModelConfirm: Bool = false
    @State private var newPhraseText: String = ""
    @State private var newPhraseCode: String = ""
    @State private var phraseSearch: String = ""

    private var isDoublePinyinMode: Bool {
        vm.config.isPrimaryDoublePinyin
    }

    private var isSelectedDictAlreadyInstalled: Bool {
        switch vm.selectedDictPackage {
        case .rimeIce: return vm.diagnosis.rimeIceInstalled && !vm.diagnosis.rimeFrostInstalled
        case .rimeFrost: return vm.diagnosis.rimeFrostInstalled
        case .customZip: return false
        }
    }

    private var installedDictBadgeText: String {
        guard let name = vm.diagnosis.installedDictName else { return "当前未安装" }
        if let ver = vm.diagnosis.installedDictVersion, !ver.isEmpty {
            return "当前已装：\(name) · \(ver)"
        }
        return "当前已装：\(name)"
    }

    private var dictActionButtonTitle: String {
        switch vm.selectedDictPackage {
        case .customZip: return "安装自定义词库"
        case .rimeIce, .rimeFrost:
            if isSelectedDictAlreadyInstalled {
                return vm.isCheckingDictUpdate ? "检查中…" : "检查更新"
            }
            return vm.diagnosis.installedDictName != nil ? "切换并安装" : "一键安装"
        }
    }

    private var filteredCustomPhrases: [CustomPhraseEntry] {
        let q = phraseSearch.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return vm.customPhrases }
        return vm.customPhrases.filter {
            $0.text.localizedCaseInsensitiveContains(q) || $0.code.localizedCaseInsensitiveContains(q)
        }
    }

    var body: some View {
        Form {
            // Optional one-time beginner onboarding banner
            if vm.showBeginnerGuide {
                Section {
                    BeginnerOnboardingBanner {
                        withAnimation(.easeOut(duration: 0.2)) {
                            vm.dismissBeginnerGuide()
                        }
                    }
                    .listRowInsets(EdgeInsets(top: 6, leading: 0, bottom: 6, trailing: 0))
                    .listRowBackground(Color.clear)
                }
            }

            // 1. Simple Status Overview
            Section {
                HStack(spacing: 12) {
                    statusCard(
                        icon: "keyboard",
                        title: "鼠须管输入法",
                        status: vm.diagnosis.squirrelInstalled ? "已安装" : "未安装",
                        isOK: vm.diagnosis.squirrelInstalled
                    )
                    statusCard(
                        icon: "snowflake",
                        title: "拼音词库",
                        status: vm.diagnosis.installedDictName.map { "已装：\($0)" } ?? "未安装",
                        isOK: vm.diagnosis.installedDictName != nil
                    )
                    statusCard(
                        icon: "sparkles",
                        title: "离线语法模型",
                        status: vm.diagnosis.wanxiangGramInstalled ? "已就绪 (\(vm.diagnosis.formattedGramSize))" : "未安装",
                        isOK: vm.diagnosis.wanxiangGramInstalled
                    )
                }
                .padding(.vertical, 4)

                if !vm.diagnosis.squirrelInstalled {
                    HStack(spacing: 8) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                        Text("需先安装鼠须管输入法本体 (.pkg)")
                            .font(.callout)
                        Spacer()
                        Button("下载鼠须管安装包") {
                            vm.openSquirrelInstallerDownload()
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.small)
                        Button("复制 brew 命令") {
                            NSPasteboard.general.clearContents()
                            NSPasteboard.general.setString("brew install --cask squirrel", forType: .string)
                            vm.showToast("已复制：brew install --cask squirrel")
                        }
                        .controlSize(.small)
                    }
                }

                HStack(spacing: 8) {
                    Image(systemName: "gearshape")
                        .foregroundStyle(.secondary)
                    Text("安装后需在系统「键盘 → 输入法」中添加鼠须管。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("打开输入法设置") {
                        vm.openSystemKeyboardSettings()
                    }
                    .controlSize(.small)
                }
            } header: {
                Text("当前状态")
            }

            // 2. Full Pinyin vs Double Pinyin
            Section {
                HStack(spacing: 6) {
                    Text("打字方式")
                    InfoHintButton(
                        title: "全拼和双拼有什么区别？",
                        message: "【全拼】就是小学学的完整拼音（如“双”打 shuang），零门槛，绝大多数人直接选全拼。\n\n【双拼】把声母和韵母各压缩成 1 个键，每个汉字永远只按 2 下（如小鹤双拼里“双”打 ul），熟练后打字极快，但需要背键位表。"
                    )
                    Spacer()
                    Picker("打字方式", selection: Binding(
                        get: { isDoublePinyinMode ? 1 : 0 },
                        set: { newMode in
                            if newMode == 0 {
                                vm.config.primarySchemaID = vm.diagnosis.rimeIceInstalled ? "rime_ice" : "luna_pinyin_simp"
                            } else if !vm.config.isPrimaryDoublePinyin {
                                vm.config.primarySchemaID = "double_pinyin_flypy"
                            }
                        }
                    )) {
                        Text("全拼（推荐）").tag(0)
                        Text("双拼").tag(1)
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .frame(width: 210)
                }

                if isDoublePinyinMode {
                    Picker("双拼方案", selection: $vm.config.primarySchemaID) {
                        ForEach(RimeSchemaCatalog.doublePinyinSchemas) { schema in
                            Text(schema.name).tag(schema.id)
                        }
                    }
                    Toggle("同步中英混输与拆字反查", isOn: $vm.config.syncDoublePinyinAuxSchemas)
                }
            } header: {
                Text("输入方式")
            }

            // 3. Dictionary Packages & Offline Grammar Model
            Section {
                // Multi-dictionary selector
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 6) {
                                Text("拼音词库方案")
                                    .font(.headline)
                                Text(installedDictBadgeText)
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(vm.diagnosis.installedDictName != nil ? Color.green : Color.orange)
                                    .padding(.horizontal, 7)
                                    .padding(.vertical, 2)
                                    .background(
                                        (vm.diagnosis.installedDictName != nil ? Color.green : Color.orange).opacity(0.14),
                                        in: Capsule()
                                    )
                                InfoHintButton(
                                    title: "词库是干嘛的？",
                                    message: "词库决定了输入法认识多少词汇。推荐「雾凇拼音」（最全最稳）；喜欢更精简、少生僻词可以选「白霜拼音」；也可以选「自定义词库」填入自己的 ZIP 链接或本地导入。"
                                )
                            }
                            Text(vm.selectedDictPackage.subtitle)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        if vm.isInstallingRimeIce {
                            Button("取消") { vm.cancelRimeIceDownload() }
                                .controlSize(.regular)
                        } else {
                            if vm.diagnosis.installedDictName != nil {
                                Button("卸载", role: .destructive) {
                                    showUninstallDictConfirm = true
                                }
                                .controlSize(.regular)
                            }
                            Button {
                                if vm.selectedDictPackage == .customZip && vm.rimeIceCustomURL.trimmingCharacters(in: .whitespaces).isEmpty {
                                    vm.importLocalRimeIceZip()
                                } else if isSelectedDictAlreadyInstalled {
                                    Task { await vm.checkDictionaryUpdate() }
                                } else {
                                    Task { await vm.downloadAndInstallRimeIce() }
                                }
                            } label: {
                                if vm.isCheckingDictUpdate {
                                    HStack(spacing: 6) {
                                        ProgressView()
                                            .controlSize(.small)
                                        Text("检查中…")
                                    }
                                } else {
                                    Label(
                                        dictActionButtonTitle,
                                        systemImage: isSelectedDictAlreadyInstalled ? "arrow.triangle.2.circlepath" : "arrow.down.circle.fill"
                                    )
                                }
                            }
                            .buttonStyle(.borderedProminent)
                            .disabled(vm.isCheckingDictUpdate)
                        }
                    }

                    Picker("选择词库", selection: $vm.selectedDictPackage) {
                        ForEach(DictionaryPackageOption.allCases) { pkg in
                            Text(pkg.title).tag(pkg)
                        }
                    }
                    .labelsHidden()

                    if vm.selectedDictPackage == .customZip {
                        HStack(spacing: 8) {
                            TextField("粘贴兼容 Rime 的词库 .zip 直链，或点右侧选择本地文件…", text: $vm.rimeIceCustomURL)
                                .textFieldStyle(.roundedBorder)
                            Button("选本地 .zip…") { vm.importLocalRimeIceZip() }
                                .controlSize(.regular)
                        }
                    }

                    if vm.isInstallingRimeIce {
                        progressBanner(progress: vm.rimeIceProgress, fallbackText: vm.rimeIceStatusMessage ?? "正在下载并安装词库…")
                    } else {
                        if let result = vm.dictUpdateCheckResult, result.package == vm.selectedDictPackage {
                            dictUpdateResultBanner(result)
                        } else if let checkErr = vm.dictUpdateCheckError {
                            dictUpdateErrorBanner(checkErr)
                        }
                        if let msg = vm.rimeIceStatusMessage {
                            Text(msg)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .padding(.vertical, 4)

                // Wanxiang grammar row with Uninstall button
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 8) {
                        VStack(alignment: .leading, spacing: 3) {
                            HStack(spacing: 6) {
                                Text("万象离线语法模型")
                                    .font(.headline)
                                Text("约 364 MB")
                                    .font(.caption2.weight(.medium))
                                    .foregroundStyle(.secondary)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(.quaternary, in: Capsule())
                                InfoHintButton(
                                    title: "离线语法模型会偷传隐私吗？",
                                    message: "不会！它只是一个纯本地只读的中文统计模型文件，不联网、不记录你的输入，用来在连打长句时判断哪几个词搭配更通顺（比如“好神奇”而不是“好神起”）。如果硬盘空间紧张，随时可以点击右侧「卸载」。"
                                )
                            }
                            Text("提升长句连打准确率，纯本地离线，随时可卸载。")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        if vm.isInstallingWanxiang {
                            Button("取消") { vm.cancelWanxiangDownload() }
                                .controlSize(.regular)
                        } else {
                            if vm.diagnosis.wanxiangGramInstalled {
                                Button("卸载", role: .destructive) {
                                    showUninstallModelConfirm = true
                                }
                                .controlSize(.regular)
                            }
                            Button {
                                Task { await vm.downloadAndInstallWanxiangGram() }
                            } label: {
                                Label(vm.diagnosis.wanxiangGramInstalled ? "重新下载" : "一键下载", systemImage: "sparkles")
                            }
                            .buttonStyle(.bordered)
                        }
                    }

                    if vm.isInstallingWanxiang {
                        progressBanner(progress: vm.wanxiangProgress, fallbackText: vm.wanxiangStatusMessage ?? "正在下载语法模型…")
                    } else if let msg = vm.wanxiangStatusMessage {
                        Text(msg)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.vertical, 4)

                // User custom phrases (custom_phrase.txt)
                ClickableDisclosure(
                    title: "自定义置顶词条",
                    badge: vm.customPhrases.isEmpty ? nil : "\(vm.customPhrases.count) 条",
                    badgeAccent: !vm.customPhrases.isEmpty,
                    isExpanded: $showCustomPhrases
                ) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("含词库自带默认短语，可添加自己的邮箱、地址等常用词。")
                            .font(.caption)
                            .foregroundStyle(.secondary)

                        HStack(spacing: 8) {
                            TextField("要打出的词条（如邮箱或人名）", text: $newPhraseText)
                                .textFieldStyle(.roundedBorder)
                            TextField("触发拼音（如 yx）", text: $newPhraseCode)
                                .textFieldStyle(.roundedBorder)
                                .frame(width: 140)
                            Button("添加") {
                                vm.addCustomPhrase(text: newPhraseText, code: newPhraseCode)
                                newPhraseText = ""
                                newPhraseCode = ""
                            }
                            .disabled(newPhraseText.trimmingCharacters(in: .whitespaces).isEmpty || newPhraseCode.trimmingCharacters(in: .whitespaces).isEmpty)
                        }

                        if !vm.customPhrases.isEmpty {
                            TextField("搜索已有词条或拼音…", text: $phraseSearch)
                                .textFieldStyle(.roundedBorder)
                                .controlSize(.small)

                            ForEach(filteredCustomPhrases.prefix(25)) { entry in
                                HStack {
                                    Text(entry.text)
                                        .font(.callout.weight(.medium))
                                    Text("← \(entry.code)")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                    Spacer()
                                    Button(role: .destructive) {
                                        vm.removeCustomPhrase(entry)
                                    } label: {
                                        Image(systemName: "trash")
                                            .font(.caption)
                                    }
                                    .buttonStyle(.borderless)
                                }
                                .padding(.vertical, 1)
                            }
                            if filteredCustomPhrases.count > 25 {
                                Text("还有 \(filteredCustomPhrases.count - 25) 条，可使用上方搜索框快速查找。")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }

                // Whole-row clickable download mirror & local import
                ClickableDisclosure(
                    title: "下载源与本地导入",
                    isExpanded: $showDownloadAdvanced
                ) {
                    VStack(alignment: .leading, spacing: 10) {
                        Picker("词库下载源", selection: $vm.rimeIceSource) {
                            ForEach(RimeIceDownloadSource.allCases) { src in
                                Text(src.title).tag(src)
                            }
                        }
                        if vm.rimeIceSource == .customMirror {
                            TextField("自定义词库 ZIP 链接", text: $vm.rimeIceCustomURL)
                                .textFieldStyle(.roundedBorder)
                        }

                        Picker("模型下载源", selection: $vm.wanxiangSource) {
                            ForEach(WanxiangDownloadSource.allCases) { src in
                                Text(src.title).tag(src)
                            }
                        }
                        if vm.wanxiangSource == .customMirror {
                            TextField("自定义 .gram 链接", text: $vm.wanxiangCustomURL)
                                .textFieldStyle(.roundedBorder)
                        }

                        HStack(spacing: 10) {
                            Button("从本地导入词库 (.zip)…") { vm.importLocalRimeIceZip() }
                                .controlSize(.small)
                            Button("从本地导入模型 (.gram)…") { vm.importLocalWanxiangGram() }
                                .controlSize(.small)
                        }

                        Toggle("安装词库时保留我现有的个性化配置", isOn: $vm.preserveCustomOnInstall)
                            .font(.callout)
                    }
                }
            } header: {
                Text("词库与智能选词")
            }

            // 4. Interactive Typing Tips Card ("换一批")
            Section {
                TypingTipsCard()
            }
        }
        .formStyle(.grouped)
        .alert("确认卸载当前词库？", isPresented: $showUninstallDictConfirm) {
            Button("取消", role: .cancel) {}
            Button("确认卸载", role: .destructive) {
                vm.uninstallInstalledDictionary()
            }
        } message: {
            Text("将清理当前目录中的词库与方案文件（卸载前会自动创建全量备份，并保留你的个人词频 *.userdb 与离线语法模型）。之后随时可以一键重新安装。")
        }
        .alert("确认卸载离线语法模型？", isPresented: $showUninstallModelConfirm) {
            Button("取消", role: .cancel) {}
            Button("确认卸载", role: .destructive) {
                vm.uninstallWanxiangGram()
            }
        } message: {
            Text("将删除本地的 wanxiang-lts-zh-hans.gram 文件（释放约 364 MB 空间），并关闭语法模型开关。之后随时可以重新一键下载。")
        }
    }

    @ViewBuilder
    private func statusCard(icon: String, title: String, status: String, isOK: Bool) -> some View {
        HStack(spacing: 10) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundStyle(isOK ? Color.green : Color.orange)
                .frame(width: 24)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 12.5, weight: .semibold))
                Text(status)
                    .font(.caption)
                    .foregroundStyle(isOK ? Color.secondary : Color.orange)
                    .lineLimit(1)
            }
            Spacer(minLength: 0)
        }
        .padding(10)
        .background(Color.secondary.opacity(0.06), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    @ViewBuilder
    private func dictUpdateResultBanner(_ result: DictionaryUpdateCheckResult) -> some View {
        let accent: Color = {
            switch result.status {
            case .upToDate: return .green
            case .updateAvailable: return .accentColor
            case .unknownLocalVersion: return .orange
            }
        }()
        let iconName: String = {
            switch result.status {
            case .upToDate: return "checkmark.circle.fill"
            case .updateAvailable: return "arrow.down.circle.fill"
            case .unknownLocalVersion: return "info.circle.fill"
            }
        }()
        let headline: String = {
            switch result.status {
            case .upToDate: return "已是最新版本"
            case .updateAvailable: return "发现新版本：\(result.remoteVersion)"
            case .unknownLocalVersion: return "远程最新版本：\(result.remoteVersion)"
            }
        }()
        let detail: String = {
            let localText = result.localVersion ?? "未识别"
            switch result.status {
            case .upToDate:
                return "本地版本：\(localText) · 远程最新：\(result.remoteVersion)"
            case .updateAvailable:
                return "当前本地版本：\(localText) → 可更新至 \(result.remoteVersion)"
            case .unknownLocalVersion:
                return "当前本地版本：\(localText)（无法自动比对，可自行决定是否更新）"
            }
        }()

        HStack(spacing: 10) {
            Image(systemName: iconName)
                .foregroundStyle(accent)
                .font(.body)
            VStack(alignment: .leading, spacing: 2) {
                Text(headline)
                    .font(.callout.weight(.semibold))
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            switch result.status {
            case .upToDate:
                Button("重新安装") {
                    Task { await vm.downloadAndInstallRimeIce() }
                }
                .controlSize(.small)
                .buttonStyle(.bordered)
            case .updateAvailable:
                Button("立即更新") {
                    Task { await vm.downloadAndInstallRimeIce() }
                }
                .controlSize(.small)
                .buttonStyle(.borderedProminent)
            case .unknownLocalVersion:
                Button("更新到最新") {
                    Task { await vm.downloadAndInstallRimeIce() }
                }
                .controlSize(.small)
                .buttonStyle(.borderedProminent)
            }
        }
        .padding(10)
        .background(accent.opacity(0.08), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(accent.opacity(0.22), lineWidth: 1)
        )
    }

    @ViewBuilder
    private func dictUpdateErrorBanner(_ message: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
            VStack(alignment: .leading, spacing: 2) {
                Text("检查更新失败")
                    .font(.callout.weight(.semibold))
                Text(message)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            Button("重试") {
                Task { await vm.checkDictionaryUpdate() }
            }
            .controlSize(.small)
            Button("直接下载覆盖") {
                Task { await vm.downloadAndInstallRimeIce() }
            }
            .controlSize(.small)
            .buttonStyle(.bordered)
        }
        .padding(10)
        .background(Color.orange.opacity(0.08), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(Color.orange.opacity(0.22), lineWidth: 1)
        )
    }

    @ViewBuilder
    private func progressBanner(progress: DownloadProgress?, fallbackText: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            if let p = progress, let frac = p.fractionCompleted {
                ProgressView(value: frac)
                HStack {
                    Text(fallbackText)
                    Spacer()
                    Text("\(Int(frac * 100))% · \(p.formattedStatus)")
                        .font(.system(.caption2, design: .monospaced))
                }
                .font(.caption2)
                .foregroundStyle(.secondary)
            } else {
                ProgressView()
                    .controlSize(.small)
                Text(fallbackText)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.top, 2)
    }
}
