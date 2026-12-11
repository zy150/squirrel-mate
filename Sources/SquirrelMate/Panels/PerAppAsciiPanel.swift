import SwiftUI
import AppKit
import SquirrelMateCore

@MainActor
private final class AppIconCache {
    static let shared = AppIconCache()
    private let cache = NSCache<NSString, NSImage>()

    func icon(for path: String) -> NSImage {
        let key = path as NSString
        if let cached = cache.object(forKey: key) {
            return cached
        }
        let img = NSWorkspace.shared.icon(forFile: path)
        img.size = NSSize(width: 28, height: 28)
        cache.setObject(img, forKey: key)
        return img
    }
}

struct PerAppAsciiPanel: View {
    @Bindable var vm: AppViewModel
    @State private var searchText: String = ""
    @State private var showAllRegularApps: Bool = false

    private var devApps: [ScannedApplication] {
        filterApps(vm.scannedApps.filter { $0.category == .terminalAndIDE || $0.category == .launcher })
    }

    private var regularApps: [ScannedApplication] {
        let allRegular = vm.scannedApps.filter { $0.category == .regular }
        let filtered = filterApps(allRegular)
        if !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || showAllRegularApps {
            return filtered
        }
        // When not searching and collapsed, only show regular apps that are already enabled
        return filtered.filter { vm.config.appOptions[$0.bundleID]?.asciiMode == true }
    }

    private var totalRegularCount: Int {
        vm.scannedApps.filter { $0.category == .regular }.count
    }

    private func filterApps(_ apps: [ScannedApplication]) -> [ScannedApplication] {
        let q = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !q.isEmpty else { return apps }
        return apps.filter {
            $0.displayName.localizedCaseInsensitiveContains(q)
                || $0.bundleID.localizedCaseInsensitiveContains(q)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            // Clean Header & Quick Action Bar
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("切到指定软件时自动切为英文")
                            .font(.headline)
                        Text("写代码或敲命令时不用反复按中英切换键，已启用 \(vm.enabledAutoEnglishCount) 个软件。")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button {
                        vm.checkAllRecommendedDevTools()
                    } label: {
                        Label("一键勾选开发工具", systemImage: "wand.and.stars")
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.regular)
                }

                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(.secondary)
                    TextField("搜索已安装的软件…", text: $searchText)
                        .textFieldStyle(.roundedBorder)

                    Button {
                        vm.pickCustomAppViaOpenPanel()
                    } label: {
                        Label("添加其他软件…", systemImage: "plus")
                    }
                    .controlSize(.regular)
                }
            }
            .padding(16)
            .background(.bar)

            Divider()

            // Virtualized List (instant switching, zero lag!)
            List {
                if !devApps.isEmpty {
                    Section("常用终端与开发工具") {
                        ForEach(devApps) { app in
                            appToggleRow(app)
                        }
                    }
                }

                Section {
                    ForEach(regularApps) { app in
                        appToggleRow(app)
                    }

                    if searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && totalRegularCount > regularApps.count {
                        Button {
                            withAnimation(.easeInOut(duration: 0.15)) {
                                showAllRegularApps.toggle()
                            }
                        } label: {
                            HStack {
                                Image(systemName: showAllRegularApps ? "chevron.up" : "chevron.down")
                                Text(showAllRegularApps ? "收起其他软件" : "展开全部 \(totalRegularCount) 个其他软件")
                            }
                            .font(.callout)
                            .foregroundStyle(Color.accentColor)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .padding(.vertical, 4)
                        }
                        .buttonStyle(.plain)
                    }
                } header: {
                    Text(showAllRegularApps || !searchText.isEmpty ? "其他软件" : "已启用的其他软件")
                }
            }
            .listStyle(.inset)
        }
    }

    @ViewBuilder
    private func appToggleRow(_ app: ScannedApplication) -> some View {
        let isEnabled = vm.config.appOptions[app.bundleID]?.asciiMode ?? false

        HStack(spacing: 10) {
            if let path = app.appPath {
                Image(nsImage: AppIconCache.shared.icon(for: path))
                    .resizable()
                    .interpolation(.high)
                    .frame(width: 26, height: 26)
            } else {
                Image(systemName: "app.fill")
                    .font(.title3)
                    .foregroundStyle(.secondary)
                    .frame(width: 26, height: 26)
            }

            Text(app.displayName)
                .font(.system(size: 13.5, weight: .medium))

            Spacer()

            Toggle("", isOn: Binding(
                get: { isEnabled },
                set: { vm.setAppAsciiMode(bundleID: app.bundleID, enabled: $0) }
            ))
            .toggleStyle(.switch)
            .labelsHidden()
        }
        .padding(.vertical, 2)
    }
}
