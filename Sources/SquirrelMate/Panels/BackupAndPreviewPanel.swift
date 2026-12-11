import SwiftUI
import AppKit
import SquirrelMateCore

private enum PreviewFileTab: String, CaseIterable, Identifiable {
    case defaultCustom = "default.custom.yaml"
    case squirrelCustom = "squirrel.custom.yaml"
    case schemaCustom = "schema_custom"

    var id: String { rawValue }
}

struct BackupAndPreviewPanel: View {
    @Bindable var vm: AppViewModel
    @State private var selectedTab: PreviewFileTab = .squirrelCustom
    @State private var showDiffMode: Bool = false
    @State private var showYAMLInspector: Bool = false
    @State private var showSandboxSection: Bool = false
    @State private var newProfileName: String = ""
    @State private var sandboxModeChoice: Int = 0 // 0 = fresh empty, 1 = clone current
    @State private var showResetConfirm: Bool = false
    @State private var snapshotPendingRestore: BackupSnapshot?

    private static let dateFormatter: DateFormatter = {
        let df = DateFormatter()
        df.dateFormat = "yyyy-MM-dd HH:mm:ss"
        return df
    }()

    var body: some View {
        Form {
            // 1. Custom Preference Profiles (Switch Anytime!)
            Section {
                HStack(spacing: 8) {
                    TextField("预设名称（如：日常微信风）…", text: $newProfileName)
                        .textFieldStyle(.roundedBorder)
                        .onSubmit {
                            saveProfile()
                        }
                    Button {
                        saveProfile()
                    } label: {
                        Label("存为预设", systemImage: "bookmark.fill")
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(newProfileName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                .padding(.vertical, 2)

                if vm.profiles.isEmpty {
                    Text("将当前皮肤、字体和习惯存为预设，随时一键切换。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(vm.profiles) { profile in
                        HStack(spacing: 10) {
                            Image(systemName: "star.circle.fill")
                                .foregroundStyle(Color.accentColor)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(profile.name)
                                    .font(.system(size: 13, weight: .semibold))
                                Text(profile.summaryText)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            Button("应用") {
                                vm.applyProfile(profile)
                            }
                            .controlSize(.small)
                            Button(role: .destructive) {
                                vm.deleteProfile(profile)
                            } label: {
                                Image(systemName: "trash")
                            }
                            .buttonStyle(.borderless)
                        }
                        .padding(.vertical, 2)
                    }
                }
            } header: {
                Text("我的配置预设（随时切换偏好）")
            }

            // 2. Backup, iCloud Sync, Restore & Factory Reset
            Section {
                Toggle(isOn: Binding(
                    get: { vm.useICloudSync },
                    set: { vm.setICloudSync($0) }
                )) {
                    HStack(spacing: 6) {
                        Text("同步到 iCloud Drive")
                        if CloudSyncPaths.isICloudDriveAvailable {
                            Text("可用")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(.green)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 1.5)
                                .background(Color.green.opacity(0.14), in: Capsule())
                        }
                    }
                }
                .disabled(!CloudSyncPaths.isICloudDriveAvailable && !vm.useICloudSync)

                HStack(spacing: 10) {
                    Button {
                        vm.createManualBackup()
                    } label: {
                        Label("立即备份", systemImage: "plus.circle.fill")
                    }
                    .buttonStyle(.bordered)

                    Button {
                        vm.openRimeDirectoryInFinder()
                    } label: {
                        Label("打开目录", systemImage: "folder")
                    }

                    Spacer()

                    if !vm.snapshots.isEmpty {
                        Button("清空备份", role: .destructive) {
                            vm.deleteAllSnapshots()
                        }
                    }

                    Button(role: .destructive) {
                        showResetConfirm = true
                    } label: {
                        Label("恢复初始", systemImage: "arrow.counterclockwise")
                    }
                }
                .padding(.vertical, 4)

                if vm.snapshots.isEmpty {
                    Text("暂无备份。保存、安装或重置前会自动创建。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(vm.snapshots) { snap in
                        snapshotRow(snap)
                    }
                }
            } header: {
                Text("配置备份与重置")
            }

            // 3. Whole-row clickable YAML Preview (Lazy-computed only when expanded!)
            Section {
                ClickableDisclosure(
                    title: "查看 YAML 配置文件",
                    isExpanded: $showYAMLInspector
                ) {
                    yamlInspectorContent
                }
            }

            // 4. Whole-row clickable Sandbox Isolation Mode (always collapsible!)
            Section {
                ClickableDisclosure(
                    title: "沙盒测试模式",
                    badge: vm.isSandboxMode ? "沙盒中" : nil,
                    badgeAccent: vm.isSandboxMode,
                    isExpanded: $showSandboxSection
                ) {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 8) {
                            Image(systemName: vm.isSandboxMode ? "flask.fill" : "checkmark.shield.fill")
                                .foregroundStyle(vm.isSandboxMode ? .orange : .green)
                            Text(vm.isSandboxMode ? "沙盒中：\(vm.targetRimeDir.lastPathComponent)" : "正式目录：~/Library/Rime")
                                .font(.callout.weight(.medium))
                                .foregroundStyle(.secondary)
                        }

                        Picker("沙盒类型", selection: $sandboxModeChoice) {
                            Text("全新空白").tag(0)
                            Text("克隆当前").tag(1)
                        }
                        .pickerStyle(.segmented)
                        .disabled(vm.isLockedByEnvVar)

                        HStack(spacing: 10) {
                            Button(sandboxModeChoice == 0 ? "新建空白沙盒" : "克隆当前沙盒") {
                                if sandboxModeChoice == 0 {
                                    vm.createFreshEmptySandbox()
                                } else {
                                    vm.cloneToTempSandbox()
                                }
                            }
                            .buttonStyle(.borderedProminent)
                            .disabled(vm.isLockedByEnvVar)

                            Button("自选目录…") {
                                vm.pickCustomSandboxFolder()
                            }
                            .disabled(vm.isLockedByEnvVar)

                            if vm.isSandboxMode && !vm.isLockedByEnvVar {
                                Button("切回正式目录") {
                                    vm.switchBackToLiveDirectory()
                                }
                            }
                        }

                        Toggle("退出软件时自动清理沙盒", isOn: $vm.autoCleanSandboxOnQuit)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .disabled(vm.isLockedByEnvVar)
                    }
                }
            }
        }
        .formStyle(.grouped)
        .alert("确认恢复为默认初始配置？", isPresented: $showResetConfirm) {
            Button("取消", role: .cancel) {}
            Button("确认重置", role: .destructive) {
                vm.resetToFactoryDefaults()
            }
        } message: {
            Text("皮肤、字体、候选数、模糊音和应用自动英文将恢复为推荐初始值（重置前会自动创建一份备份，不会删除你的词库和个人词频）。")
        }
        .alert("确认恢复此备份？", isPresented: Binding(
            get: { snapshotPendingRestore != nil },
            set: { if !$0 { snapshotPendingRestore = nil } }
        ), presenting: snapshotPendingRestore) { snap in
            Button("取消", role: .cancel) { snapshotPendingRestore = nil }
            Button("确认恢复", role: .destructive) {
                let target = snap
                snapshotPendingRestore = nil
                vm.restoreSnapshot(target)
            }
        } message: { snap in
            Text("将恢复到 \(Self.dateFormatter.string(from: snap.metadata.createdAt)) 的配置状态（恢复前会自动先备份当前配置）。")
        }
    }

    private func saveProfile() {
        let trimmed = newProfileName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        vm.saveCurrentAsProfile(name: trimmed)
        newProfileName = ""
    }

    @ViewBuilder
    private func snapshotRow(_ snap: BackupSnapshot) -> some View {
        let isPatch = snap.metadata.kind == .configPatch
        HStack(spacing: 10) {
            Image(systemName: isPatch ? "doc.text.fill" : "archivebox.fill")
                .foregroundStyle(isPatch ? Color.blue : Color.purple)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(snap.metadata.kind.displayTitle)
                        .font(.system(size: 13, weight: .medium))
                    Text(snap.metadata.formattedSize)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                Text(Self.dateFormatter.string(from: snap.metadata.createdAt))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Button("恢复") {
                snapshotPendingRestore = snap
            }
            .controlSize(.small)

            Button(role: .destructive) {
                vm.deleteSnapshot(snap)
            } label: {
                Image(systemName: "trash")
            }
            .buttonStyle(.borderless)
        }
        .padding(.vertical, 2)
    }

    @ViewBuilder
    private var yamlInspectorContent: some View {
        let patches = vm.currentPatches
        let fileName: String = {
            switch selectedTab {
            case .defaultCustom: return "default.custom.yaml"
            case .squirrelCustom: return "squirrel.custom.yaml"
            case .schemaCustom: return patches.activeSchemaFileName
            }
        }()
        let yamlText: String = {
            switch selectedTab {
            case .defaultCustom: return patches.defaultCustomYAML
            case .squirrelCustom: return patches.squirrelCustomYAML
            case .schemaCustom: return patches.activeSchemaCustomYAML
            }
        }()

        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Picker("文件", selection: $selectedTab) {
                    Text("default.custom.yaml").tag(PreviewFileTab.defaultCustom)
                    Text("squirrel.custom.yaml").tag(PreviewFileTab.squirrelCustom)
                    Text(patches.activeSchemaFileName).tag(PreviewFileTab.schemaCustom)
                }
                .pickerStyle(.segmented)
                .labelsHidden()

                Spacer()

                Toggle("Diff 对比", isOn: $showDiffMode)
                    .toggleStyle(.checkbox)

                Button("复制") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(yamlText, forType: .string)
                    vm.showToast("已复制 \(fileName)")
                }
                .controlSize(.small)
            }

            ScrollView([.vertical, .horizontal]) {
                if showDiffMode {
                    let oldContent = vm.diskFileContents(fileName: fileName)
                    let diffLines = YAMLDiffEngine.diff(oldText: oldContent, newText: yamlText)
                    LazyVStack(alignment: .leading, spacing: 1) {
                        ForEach(diffLines) { line in
                            HStack(spacing: 6) {
                                Text(line.kind == .added ? "+" : (line.kind == .removed ? "-" : " "))
                                    .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                                    .foregroundStyle(line.kind == .added ? .green : (line.kind == .removed ? .red : .secondary))
                                    .frame(width: 12)
                                Text(line.text)
                                    .font(.system(size: 11.5, design: .monospaced))
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 1)
                            .background(
                                line.kind == .added ? Color.green.opacity(0.12)
                                    : (line.kind == .removed ? Color.red.opacity(0.12) : Color.clear)
                            )
                        }
                    }
                    .padding(.vertical, 6)
                } else {
                    Text(yamlText)
                        .font(.system(size: 12, design: .monospaced))
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(10)
                }
            }
            .frame(height: 220)
            .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.10), lineWidth: 0.8)
            )
        }
    }
}
