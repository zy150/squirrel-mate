import SwiftUI
import AppKit
import SquirrelMateCore

@MainActor
final class SquirrelMateAppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }
}

@main
struct SquirrelMateApp: App {
    @NSApplicationDelegateAdaptor(SquirrelMateAppDelegate.self) private var appDelegate
    @State private var viewModel = AppViewModel()

    var body: some Scene {
        WindowGroup("鼠须管伴侣 SquirrelMate") {
            MainWindowView(vm: viewModel)
                .frame(minWidth: 960, minHeight: 660)
        }
        .defaultSize(width: 1080, height: 750)
        .commands {
            CommandGroup(replacing: .saveItem) {
                Button(viewModel.isSandboxMode ? "写入沙盒目录" : "保存并重新部署鼠须管") {
                    Task { await viewModel.saveAndDeploy() }
                }
                .keyboardShortcut("s", modifiers: .command)

                Button("重新从磁盘读取配置") {
                    viewModel.reloadFromDisk()
                    viewModel.showToast("已重新加载磁盘配置")
                }
                .keyboardShortcut("r", modifiers: .command)

                Divider()

                Button("立即创建备份快照") {
                    viewModel.createManualBackup()
                }
                .keyboardShortcut("b", modifiers: [.command, .shift])

                Button("在 Finder 中打开 Rime 配置目录") {
                    viewModel.openRimeDirectoryInFinder()
                }
                .keyboardShortcut("o", modifiers: [.command, .shift])
            }

            CommandMenu("导航") {
                ForEach(Array(SidebarPanel.allCases.enumerated()), id: \.element.id) { idx, panel in
                    Button(panel.title) {
                        viewModel.selectedPanel = panel
                    }
                    .keyboardShortcut(KeyEquivalent(Character("\(idx + 1)")), modifiers: .command)
                }
            }
        }
    }
}
