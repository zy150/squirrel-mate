import SwiftUI
import AppKit
import SquirrelMateCore

@MainActor
final class SquirrelMateAppDelegate: NSObject, NSApplicationDelegate {
    weak var viewModel: AppViewModel?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        true
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard let vm = viewModel, vm.hasUnsavedChanges else {
            return .terminateNow
        }
        let alert = NSAlert()
        alert.messageText = "还有未生效的修改"
        alert.informativeText = "你刚刚调整了输入法配置但尚未点击「保存并生效」，退出前要先保存吗？"
        alert.alertStyle = .warning
        alert.addButton(withTitle: "保存并退出")
        alert.addButton(withTitle: "放弃修改并退出")
        alert.addButton(withTitle: "取消")

        let response = alert.runModal()
        switch response {
        case .alertFirstButtonReturn:
            Task { @MainActor in
                await vm.saveAndDeploy()
                sender.reply(toApplicationShouldTerminate: true)
            }
            return .terminateLater
        case .alertSecondButtonReturn:
            return .terminateNow
        default:
            return .terminateCancel
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        viewModel?.cleanupManagedSandboxOnQuitIfNeeded()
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
                .onAppear {
                    appDelegate.viewModel = viewModel
                }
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
