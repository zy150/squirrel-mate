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
    @State private var snapshotPendingRestore: BackupSnapshot?

    private var patches: GeneratedPatchFiles {
        vm.currentPatches
    }

    private var activeTabFileName: String {
        switch selectedTab {
        case .defaultCustom: return "default.custom.yaml"
        case .squirrelCustom: return "squirrel.custom.yaml"
        case .schemaCustom: return patches.activeSchemaFileName
        }
    }

    private var activeGeneratedYAML: String {
        switch selectedTab {
        case .defaultCustom: return patches.defaultCustomYAML
        case .squirrelCustom: return patches.squirrelCustomYAML
        case .schemaCustom: return patches.activeSchemaCustomYAML
        }
    }

    private var activeDiffLines: [YAMLDiffLine] {
        let oldContent = vm.diskFileContents(fileName: activeTabFileName)
        return YAMLDiffEngine.diff(oldText: oldContent, newText: activeGeneratedYAML)
    }

    var body: some View {
        Form {
            // 1. Target Directory & Safe Sandbox Mode
            Section {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 8) {
                        Image(systemName: vm.isSandboxMode ? "flask.fill" : "checkmark.shield.fill")
                            .font(.title3)
                            .foregroundStyle(vm.isSandboxMode ? .orange : .green)

                        VStack(alignment: .leading, spacing: 2) {
                            HStack(spacing: 6) {
                                Text(vm.isSandboxMode ? "当前处于：沙盒隔离实验模式" : "当前处于：正式鼠须管目录")
                                    .font(.headline)
                                if vm.isLockedByEnvVar {
                                    Text("SQUIRREL_MATE_RIME_DIR 锁定")
                                        .font(.system(size: 10, weight: .semibold, design: .monospaced))
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 2)
                                        .background(Color.orange.opacity(0.2), in: Capsule())
                                }
                            }
                            Text(vm.targetRimeDir.path)
                                .font(.system(.caption, design: .monospaced))
                                .foregroundStyle(.secondary)
                                .textSelection(.enabled)
                        }

                        Spacer()

                        Button {
                            vm.openRimeDirectoryInFinder()
                        } label: {
                            Label("在 Finder 中打开", systemImage: "folder")
                        }
                    }

                    if vm.isSandboxMode {
                        Text("沙盒安全铁律：在沙盒隔离模式下点击「保存」仅将 *.custom.yaml 写入上述沙盒文件夹，绝不修改 ~/Library/Rime，也绝不触发系统 Squirrel --reload。")
                            .font(.caption)
                            .foregroundStyle(.orange)
                    }

                    HStack(spacing: 10) {
                        Button {
                            vm.cloneToTempSandbox()
                        } label: {
                            Label("从当前配置克隆测试沙盒", systemImage: "doc.on.doc")
                        }
                        .disabled(vm.isLockedByEnvVar)

                        Button {
                            vm.pickCustomSandboxFolder()
                        } label: {
                            Label("选择自定义沙盒目录...", systemImage: "folder.badge.gearshape")
                        }
                        .disabled(vm.isLockedByEnvVar)

                        if vm.isSandboxMode && !vm.isLockedByEnvVar {
                            Button {
                                vm.switchBackToLiveDirectory()
                            } label: {
                                Label("切回正式目录 (~/Library/Rime)", systemImage: "arrow.uturn.backward.circle.fill")
                            }
                            .buttonStyle(.borderedProminent)
                        }
                    }
                }
                .padding(.vertical, 4)
            } header: {
                Text("目标配置目录与安全沙盒隔离")
            }

            // 2. Transparent YAML Patch Preview & Unified Diff
            Section {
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

                        Picker("视图", selection: $showDiffMode) {
                            Text("完整 YAML 预览").tag(false)
                            Text("与磁盘 Diff 对比").tag(true)
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                        .frame(width: 210)

                        Button {
                            NSPasteboard.general.clearContents()
                            NSPasteboard.general.setString(activeGeneratedYAML, forType: .string)
                            vm.showToast("已复制 \(activeTabFileName) 内容到剪贴板")
                        } label: {
                            Label("复制", systemImage: "doc.on.clipboard")
                        }
                        .controlSize(.small)
                    }

                    ScrollView([.vertical, .horizontal]) {
                        if showDiffMode {
                            diffCodeView
                        } else {
                            Text(activeGeneratedYAML)
                                .font(.system(size: 12, design: .monospaced))
                                .textSelection(.enabled)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(10)
                        }
                    }
                    .frame(height: 250)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(Color(nsColor: .textBackgroundColor))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .strokeBorder(Color.primary.opacity(0.1), lineWidth: 0.8)
                    )
                }
                .padding(.vertical, 4)
            } header: {
                Text("待写入补丁透明预览 & Diff 对比（100% 遵循斜杠键契约，无损保留未知字段）")
            }

            // 3. Time Machine Backup Snapshot Manager
            Section {
                HStack {
                    Button {
                        vm.createManualBackup()
                    } label: {
                        Label("立即创建手动全量备份", systemImage: "plus.circle.fill")
                    }
                    .buttonStyle(.borderedProminent)

                    Button {
                        vm.openBackupsDirectoryInFinder()
                    } label: {
                        Label("打开备份仓库目录", systemImage: "externaldrive")
                    }

                    Spacer()

                    Text("共 \(vm.snapshots.count) 份历史快照")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                if vm.snapshots.isEmpty {
                    Text("暂无历史快照。每次点击「保存并重新部署」或安装词库前都会自动为您生成时光机快照。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .padding(.vertical, 6)
                } else {
                    ForEach(vm.snapshots) { snap in
                        snapshotRow(snap)
                    }
                }
            } header: {
                Text("时光机备份中心 (~/Library/Application Support/SquirrelMate/Backups)")
            }
        }
        .formStyle(.grouped)
        .alert(
            "确认恢复到此备份快照？",
            isPresented: Binding(
                get: { snapshotPendingRestore != nil },
                set: { if !$0 { snapshotPendingRestore = nil } }
            ),
            presenting: snapshotPendingRestore
        ) { snap in
            Button("确认恢复（自动保护当前状态）") {
                vm.restoreSnapshot(snap)
                snapshotPendingRestore = nil
            }
            Button("取消", role: .cancel) {
                snapshotPendingRestore = nil
            }
        } message: { snap in
            Text("恢复前会自动为当前配置创建一份防悔快照，随后将 \(snap.id) 还原至 \(vm.targetRimeDir.path)。")
        }
    }

    private var diffCodeView: some View {
        let lines = activeDiffLines
        let hasChanges = lines.contains { $0.kind != .unchanged }

        return VStack(alignment: .leading, spacing: 1) {
            if !hasChanges {
                Text("✓ 待写入内容与当前磁盘文件 \(activeTabFileName) 完全一致（无差异）")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.green)
                    .padding(10)
            } else {
                ForEach(lines) { line in
                    HStack(spacing: 6) {
                        Text(line.prefixSymbol)
                            .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                            .foregroundStyle(diffTextColor(line.kind))
                            .frame(width: 12)
                        Text(line.text)
                            .font(.system(size: 11.5, design: .monospaced))
                            .foregroundStyle(diffTextColor(line.kind))
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 1)
                    .background(diffBackgroundColor(line.kind))
                }
            }
        }
        .padding(.vertical, 6)
    }

    private func diffTextColor(_ kind: YAMLDiffKind) -> Color {
        switch kind {
        case .unchanged: return .primary.opacity(0.75)
        case .added: return .green
        case .removed: return .red
        }
    }

    private func diffBackgroundColor(_ kind: YAMLDiffKind) -> Color {
        switch kind {
        case .unchanged: return .clear
        case .added: return Color.green.opacity(0.12)
        case .removed: return Color.red.opacity(0.12)
        }
    }

    @ViewBuilder
    private func snapshotRow(_ snap: BackupSnapshot) -> some View {
        HStack(spacing: 12) {
            Image(systemName: snap.metadata.kind.isLightweight ? "doc.text.magnifyingglass" : "archivebox.fill")
                .font(.title3)
                .foregroundStyle(snap.metadata.kind.isLightweight ? .blue : Color.accentColor)
                .frame(width: 28)

            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(snap.metadata.createdAt.formatted(date: .numeric, time: .standard))
                        .font(.system(size: 13, weight: .semibold))
                    Text(snap.metadata.kind.displayTitle)
                        .font(.system(size: 10, weight: .medium))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1.5)
                        .background(.quaternary, in: Capsule())
                    Text("\(snap.metadata.fileCount) 项 · \(snap.metadata.formattedSize)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Text(snap.metadata.sampleFiles.isEmpty ? snap.metadata.note : "包含：\(snap.metadata.sampleFiles.joined(separator: ", "))")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer()

            Button("一键恢复") {
                snapshotPendingRestore = snap
            }
            .controlSize(.small)

            Button(role: .destructive) {
                vm.deleteSnapshot(snap)
            } label: {
                Image(systemName: "trash")
            }
            .buttonStyle(.borderless)
            .help("删除此备份快照")
        }
        .padding(.vertical, 3)
    }
}
