import SwiftUI
import AppKit
import SquirrelMateCore

struct PerAppAsciiPanel: View {
    @Bindable var vm: AppViewModel
    @State private var searchText: String = ""
    @State private var manualBundleIDInput: String = ""

    private var filteredApps: [ScannedApplication] {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return vm.scannedApps }
        return vm.scannedApps.filter {
            $0.displayName.localizedCaseInsensitiveContains(q)
                || $0.bundleID.localizedCaseInsensitiveContains(q)
        }
    }

    private var unscannedConfiguredBundleIDs: [String] {
        let scannedSet = Set(vm.scannedApps.map(\.bundleID))
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        return vm.config.appOptions.keys
            .filter { !scannedSet.contains($0) }
            .filter { q.isEmpty || $0.localizedCaseInsensitiveContains(q) }
            .sorted()
    }

    var body: some View {
        Form {
            // 1. Quick Actions & Explanation
            Section {
                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: "terminal.fill")
                            .font(.title3)
                            .foregroundStyle(Color.accentColor)
                        VStack(alignment: .leading, spacing: 3) {
                            Text("切到终端与代码编辑器自动切英文 (app_options)")
                                .font(.headline)
                            Text("雾凇拼音自带的 squirrel.yaml 会清空鼠须管出厂的终端自动英文列表。在此勾选应用后，SquirrelMate 会通过补丁写入 app_options/<BundleID>/ascii_mode: true，切换到对应应用窗口时自动进入英文模式。")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }

                    HStack(spacing: 10) {
                        Button {
                            vm.checkAllRecommendedDevTools()
                        } label: {
                            Label("一键勾选已安装的开发与终端工具", systemImage: "wand.and.stars")
                        }
                        .buttonStyle(.borderedProminent)

                        Button {
                            vm.pickCustomAppViaOpenPanel()
                        } label: {
                            Label("选择其他应用 (.app)...", systemImage: "plus.app")
                        }

                        Button {
                            Task { await vm.refreshScannedApps() }
                        } label: {
                            Label("重新扫描", systemImage: "arrow.clockwise")
                        }

                        Spacer()

                        Text("已启用 \(vm.enabledAutoEnglishCount) 个应用")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(Color.accentColor)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(Color.accentColor.opacity(0.12), in: Capsule())
                    }

                    HStack(spacing: 8) {
                        Image(systemName: "magnifyingglass")
                            .foregroundStyle(.secondary)
                        TextField("搜索应用名称或 Bundle ID（如 Terminal, VSCode, Antigravity, Cursor...）", text: $searchText)
                            .textFieldStyle(.roundedBorder)

                        Divider().frame(height: 18)

                        TextField("手动输入 Bundle ID", text: $manualBundleIDInput)
                            .textFieldStyle(.roundedBorder)
                            .font(.system(.caption, design: .monospaced))
                            .frame(width: 195)
                            .onSubmit {
                                submitManualBundleID()
                            }
                        Button("添加") {
                            submitManualBundleID()
                        }
                        .disabled(manualBundleIDInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }
                .padding(.vertical, 4)
            }

            // 2. Unscanned Manual / Pre-existing Configured Bundle IDs
            if !unscannedConfiguredBundleIDs.isEmpty {
                Section {
                    ForEach(unscannedConfiguredBundleIDs, id: \.self) { bid in
                        manualBundleRow(bid)
                    }
                } header: {
                    Text("自定义或未在标准目录扫描到的已配置 Bundle ID")
                }
            }

            // 3. Categorized Installed Apps
            ForEach([AppCategory.terminalAndIDE, AppCategory.launcher, AppCategory.regular], id: \.rawValue) { category in
                let items = filteredApps.filter { $0.category == category }
                if !items.isEmpty {
                    Section {
                        ForEach(items) { app in
                            scannedAppRow(app)
                        }
                    } header: {
                        Text("\(category.sectionTitle)（\(items.count)）")
                    }
                }
            }
        }
        .formStyle(.grouped)
    }

    private func submitManualBundleID() {
        let trimmed = manualBundleIDInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        vm.addManualBundleID(trimmed)
        manualBundleIDInput = ""
    }

    @ViewBuilder
    private func scannedAppRow(_ app: ScannedApplication) -> some View {
        let opt = vm.config.appOptions[app.bundleID]
        let asciiOn = opt?.asciiMode ?? false
        let noInlineOn = opt?.noInline ?? false

        HStack(spacing: 10) {
            AppIconView(appPath: app.appPath)
                .frame(width: 28, height: 28)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(app.displayName)
                        .font(.system(size: 13, weight: .medium))
                    if app.isTerminal {
                        Text("终端")
                            .font(.system(size: 9.5, weight: .semibold))
                            .foregroundStyle(.blue)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1)
                            .background(Color.blue.opacity(0.12), in: Capsule())
                    }
                }
                Text(app.bundleID)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(.secondary)
            }

            Spacer()

            if app.isTerminal || noInlineOn {
                Toggle("禁用行内预编辑 (no_inline)", isOn: Binding(
                    get: { noInlineOn },
                    set: { vm.setAppNoInline(bundleID: app.bundleID, enabled: $0) }
                ))
                .toggleStyle(.checkbox)
                .font(.caption)
                .foregroundStyle(.secondary)
                .padding(.trailing, 8)
            }

            Toggle("默认英文", isOn: Binding(
                get: { asciiOn },
                set: { vm.setAppAsciiMode(bundleID: app.bundleID, enabled: $0) }
            ))
            .toggleStyle(.switch)
            .labelsHidden()
        }
        .padding(.vertical, 2)
    }

    @ViewBuilder
    private func manualBundleRow(_ bundleID: String) -> some View {
        let opt = vm.config.appOptions[bundleID]
        let asciiOn = opt?.asciiMode ?? false
        let noInlineOn = opt?.noInline ?? false

        HStack(spacing: 10) {
            Image(systemName: "app.dashed")
                .font(.title3)
                .foregroundStyle(.secondary)
                .frame(width: 28, height: 28)

            VStack(alignment: .leading, spacing: 2) {
                Text(bundleID)
                    .font(.system(size: 12.5, weight: .medium, design: .monospaced))
                Text("手动添加或已有配置项")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Toggle("no_inline", isOn: Binding(
                get: { noInlineOn },
                set: { vm.setAppNoInline(bundleID: bundleID, enabled: $0) }
            ))
            .toggleStyle(.checkbox)
            .font(.caption)
            .foregroundStyle(.secondary)
            .padding(.trailing, 8)

            Toggle("默认英文", isOn: Binding(
                get: { asciiOn },
                set: { vm.setAppAsciiMode(bundleID: bundleID, enabled: $0) }
            ))
            .toggleStyle(.switch)
            .labelsHidden()
        }
    }
}

private struct AppIconView: View {
    let appPath: String?

    var body: some View {
        if let appPath, FileManager.default.fileExists(atPath: appPath) {
            Image(nsImage: NSWorkspace.shared.icon(forFile: appPath))
                .resizable()
                .interpolation(.high)
                .aspectRatio(contentMode: .fit)
        } else {
            Image(systemName: "app.fill")
                .font(.title2)
                .foregroundStyle(.secondary)
        }
    }
}
