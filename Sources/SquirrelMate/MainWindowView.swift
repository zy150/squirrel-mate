import SwiftUI
import SquirrelMateCore

struct MainWindowView: View {
    @Bindable var vm: AppViewModel
    // Lazily mount panels on first visit and keep them alive for 0ms instant switching!
    @State private var mountedPanels: Set<SidebarPanel> = [.schemas]

    private var shouldShowPreview: Bool {
        vm.selectedPanel == .appearance || vm.selectedPanel == .habits
    }

    var body: some View {
        NavigationSplitView {
            sidebarContent
                .navigationSplitViewColumnWidth(min: 176, ideal: 190, max: 220)
        } detail: {
            ZStack(alignment: .bottom) {
                VStack(spacing: 0) {
                    if shouldShowPreview {
                        CandidateBarPreviewView(vm: vm)
                    }

                    // Keep mounted panels alive so switching tabs never tears down & rebuilds NSTableView Forms
                    ZStack {
                        if mountedPanels.contains(.schemas) {
                            SchemaAndDictPanel(vm: vm)
                                .opacity(vm.selectedPanel == .schemas ? 1 : 0)
                                .allowsHitTesting(vm.selectedPanel == .schemas)
                        }
                        if mountedPanels.contains(.appearance) {
                            AppearancePanel(vm: vm)
                                .opacity(vm.selectedPanel == .appearance ? 1 : 0)
                                .allowsHitTesting(vm.selectedPanel == .appearance)
                        }
                        if mountedPanels.contains(.habits) {
                            TypingHabitsPanel(vm: vm)
                                .opacity(vm.selectedPanel == .habits ? 1 : 0)
                                .allowsHitTesting(vm.selectedPanel == .habits)
                        }
                        if mountedPanels.contains(.apps) {
                            PerAppAsciiPanel(vm: vm)
                                .opacity(vm.selectedPanel == .apps ? 1 : 0)
                                .allowsHitTesting(vm.selectedPanel == .apps)
                        }
                        if mountedPanels.contains(.backups) {
                            BackupAndPreviewPanel(vm: vm)
                                .opacity(vm.selectedPanel == .backups ? 1 : 0)
                                .allowsHitTesting(vm.selectedPanel == .backups)
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

                    bottomDeployBar
                }

                if let toast = vm.toastMessage {
                    toastOverlay(message: toast, isError: vm.toastIsError)
                        .padding(.bottom, 62)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
        }
        .navigationTitle("鼠须管伴侣 · \(vm.selectedPanel.title)")
        .onChange(of: vm.selectedPanel) { _, newPanel in
            mountedPanels.insert(newPanel)
        }
        .onChange(of: vm.config) { _, _ in
            vm.scheduleAutoDeployIfNeeded()
        }
    }

    private var sidebarContent: some View {
        List(SidebarPanel.allCases, selection: $vm.selectedPanel) { panel in
            Label(panel.title, systemImage: panel.iconName)
                .font(.system(size: 13.5, weight: .medium))
                .padding(.vertical, 3)
                .tag(panel)
        }
        .listStyle(.sidebar)
        .safeAreaInset(edge: .bottom) {
            VStack(alignment: .leading, spacing: 4) {
                Divider()
                HStack(spacing: 6) {
                    Circle()
                        .fill(vm.diagnosis.squirrelInstalled ? Color.green : Color.orange)
                        .frame(width: 7, height: 7)
                    Text(vm.diagnosis.squirrelInstalled ? "鼠须管已就绪" : "未安装鼠须管")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                    Spacer()
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
            }
            .background(.bar)
        }
    }

    private var bottomDeployBar: some View {
        VStack(spacing: 0) {
            Divider()
            HStack(spacing: 12) {
                if vm.isSandboxMode {
                    Button {
                        vm.selectedPanel = .backups
                    } label: {
                        Label("沙盒测试中", systemImage: "flask.fill")
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(.orange)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(Color.orange.opacity(0.14), in: Capsule())
                    }
                    .buttonStyle(.plain)
                }

                HStack(spacing: 6) {
                    Circle()
                        .fill(vm.hasUnsavedChanges ? Color.orange : Color.green)
                        .frame(width: 7, height: 7)
                    Text(vm.hasUnsavedChanges ? "有未保存的修改" : "已生效")
                        .font(.system(size: 12.5))
                        .foregroundStyle(vm.hasUnsavedChanges ? .primary : .secondary)
                }

                Spacer()

                Toggle("自动生效", isOn: $vm.autoDeployOnChange)
                    .toggleStyle(.checkbox)
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .help("开启后每次调整设置停顿 1 秒自动保存并重新部署鼠须管")

                if vm.hasUnsavedChanges {
                    Button("还原") {
                        vm.revertUnsavedChanges()
                    }
                    .disabled(vm.isDeploying)
                }

                Button {
                    Task { await vm.saveAndDeploy() }
                } label: {
                    HStack(spacing: 6) {
                        if vm.isDeploying {
                            ProgressView()
                                .controlSize(.small)
                        }
                        Text(vm.isSandboxMode ? "写入沙盒" : "保存并生效")
                            .fontWeight(.semibold)
                    }
                    .padding(.horizontal, 6)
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
