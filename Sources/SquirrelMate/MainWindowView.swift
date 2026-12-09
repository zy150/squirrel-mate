import SwiftUI
import SquirrelMateCore

struct MainWindowView: View {
    @Bindable var vm: AppViewModel

    var body: some View {
        NavigationSplitView {
            sidebarContent
                .navigationSplitViewColumnWidth(min: 205, ideal: 220, max: 250)
        } detail: {
            ZStack(alignment: .bottom) {
                VStack(spacing: 0) {
                    // 1. Persistent Top Live WYSIWYG Candidate Bar Preview
                    CandidateBarPreviewView(vm: vm)

                    // 2. Active Panel Content
                    Group {
                        switch vm.selectedPanel {
                        case .schemas:
                            SchemaAndDictPanel(vm: vm)
                        case .appearance:
                            AppearancePanel(vm: vm)
                        case .habits:
                            TypingHabitsPanel(vm: vm)
                        case .apps:
                            PerAppAsciiPanel(vm: vm)
                        case .backups:
                            BackupAndPreviewPanel(vm: vm)
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

                    // 3. Persistent Bottom Status & Deploy Bar
                    bottomDeployBar
                }

                // Floating Toast Banner
                if let toast = vm.toastMessage {
                    toastOverlay(message: toast, isError: vm.toastIsError)
                        .padding(.bottom, 64)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
        }
        .navigationTitle("鼠须管伴侣 SquirrelMate — \(vm.selectedPanel.title)")
    }

    private var sidebarContent: some View {
        List(SidebarPanel.allCases, selection: $vm.selectedPanel) { panel in
            Label {
                VStack(alignment: .leading, spacing: 1.5) {
                    Text(panel.title)
                        .font(.system(size: 13, weight: .medium))
                    Text(panel.subtitle)
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 2)
            } icon: {
                Image(systemName: panel.iconName)
                    .font(.system(size: 14, weight: .semibold))
            }
            .tag(panel)
        }
        .listStyle(.sidebar)
        .safeAreaInset(edge: .bottom) {
            VStack(alignment: .leading, spacing: 6) {
                Divider()
                HStack(spacing: 6) {
                    Circle()
                        .fill(vm.diagnosis.squirrelInstalled ? Color.green : Color.orange)
                        .frame(width: 7, height: 7)
                    Text(vm.diagnosis.squirrelInstalled
                         ? "鼠须管 v\(vm.diagnosis.squirrelVersion ?? "1.x")"
                         : "未安装鼠须管")
                        .font(.caption.weight(.medium))
                    Spacer()
                }
                Text("主方案：\(RimeSchemaCatalog.descriptor(for: vm.config.primarySchemaID).name)")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(.bar)
        }
    }

    private var bottomDeployBar: some View {
        VStack(spacing: 0) {
            Divider()
            HStack(spacing: 12) {
                // Target Directory / Sandbox Indicator
                Button {
                    vm.selectedPanel = .backups
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: vm.isSandboxMode ? "flask.fill" : "folder.fill")
                            .foregroundStyle(vm.isSandboxMode ? .orange : .secondary)
                        Text(vm.isSandboxMode ? "沙盒隔离模式" : "~/Library/Rime")
                            .font(.system(size: 11.5, weight: .semibold, design: vm.isSandboxMode ? .default : .monospaced))
                            .foregroundStyle(vm.isSandboxMode ? .orange : .primary)
                    }
                    .padding(.horizontal, 9)
                    .padding(.vertical, 4)
                    .background(
                        (vm.isSandboxMode ? Color.orange.opacity(0.15) : Color.secondary.opacity(0.10)),
                        in: Capsule()
                    )
                }
                .buttonStyle(.plain)
                .help("点击管理目标配置目录与沙盒模式：\(vm.targetRimeDir.path)")

                // Unsaved Changes Indicator
                HStack(spacing: 5) {
                    Circle()
                        .fill(vm.hasUnsavedChanges ? Color.orange : Color.green)
                        .frame(width: 7, height: 7)
                    Text(vm.hasUnsavedChanges ? "有待保存的更改" : "已与磁盘配置同步")
                        .font(.system(size: 12))
                        .foregroundStyle(vm.hasUnsavedChanges ? .primary : .secondary)
                }

                Spacer()

                if vm.selectedPanel != .backups {
                    Button {
                        vm.selectedPanel = .backups
                    } label: {
                        Label("YAML 预览", systemImage: "doc.text.magnifyingglass")
                    }
                    .controlSize(.regular)
                }

                Button("恢复磁盘配置") {
                    vm.revertUnsavedChanges()
                }
                .disabled(!vm.hasUnsavedChanges || vm.isDeploying)

                Button {
                    Task { await vm.saveAndDeploy() }
                } label: {
                    HStack(spacing: 6) {
                        if vm.isDeploying {
                            ProgressView()
                                .controlSize(.small)
                        } else {
                            Image(systemName: vm.isSandboxMode ? "square.and.arrow.down.fill" : "bolt.horizontal.circle.fill")
                        }
                        Text(vm.isSandboxMode ? "写入沙盒目录 (⌘S)" : "保存并重新部署 (⌘S)")
                            .fontWeight(.semibold)
                    }
                    .padding(.horizontal, 4)
                }
                .buttonStyle(.borderedProminent)
                .disabled(vm.isDeploying)
                .keyboardShortcut("s", modifiers: .command)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(.bar)
        }
    }

    @ViewBuilder
    private func toastOverlay(message: String, isError: Bool) -> some View {
        HStack(spacing: 8) {
            Image(systemName: isError ? "exclamationmark.octagon.fill" : "checkmark.circle.fill")
                .foregroundStyle(isError ? .red : .green)
            Text(message)
                .font(.system(size: 12.5, weight: .medium))
                .lineLimit(2)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .background(.regularMaterial, in: Capsule())
        .overlay(
            Capsule()
                .strokeBorder(isError ? Color.red.opacity(0.35) : Color.primary.opacity(0.12), lineWidth: 0.8)
        )
        .shadow(color: .black.opacity(0.18), radius: 10, x: 0, y: 4)
    }
}
