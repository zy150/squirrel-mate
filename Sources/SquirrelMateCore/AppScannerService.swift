import Foundation
import AppKit

public enum AppCategory: Int, Comparable, Sendable {
    case terminalAndIDE = 0
    case launcher = 1
    case regular = 2

    public static func < (lhs: AppCategory, rhs: AppCategory) -> Bool {
        lhs.rawValue < rhs.rawValue
    }

    public var sectionTitle: String {
        switch self {
        case .terminalAndIDE: return "开发与终端工具（推荐自动英文）"
        case .launcher: return "效率启动器"
        case .regular: return "本机其他应用"
        }
    }
}

public struct ScannedApplication: Identifiable, Equatable, Hashable, Sendable {
    public var id: String { bundleID }
    public let bundleID: String
    public let displayName: String
    public let appPath: String?
    public let category: AppCategory
    public let isTerminal: Bool

    public init(
        bundleID: String,
        displayName: String,
        appPath: String?,
        category: AppCategory,
        isTerminal: Bool
    ) {
        self.bundleID = bundleID
        self.displayName = displayName
        self.appPath = appPath
        self.category = category
        self.isTerminal = isTerminal
    }
}

public enum AppScannerService {
    public static let knownTerminalBundleIDs: Set<String> = [
        "com.apple.Terminal",
        "com.googlecode.iterm2",
        "dev.warp.Warp-Stable",
        "com.mitchellh.ghostty",
        "org.alacritty",
        "net.kovidgoyal.kitty",
        "com.github.wez.wezterm",
        "co.zeit.hyper"
    ]

    public static let knownIDEBundleIDs: Set<String> = [
        "com.google.antigravity",
        "com.todesktop.230313mzl4w4u92", // Cursor
        "com.microsoft.VSCode",
        "com.microsoft.VSCodeInsiders",
        "com.visualstudio.code.oss",
        "com.vscodium",
        "com.apple.dt.Xcode",
        "dev.zed.Zed",
        "com.sublimetext.4",
        "com.sublimetext.3",
        "com.panic.Nova"
    ]

    public static let knownLauncherBundleIDs: Set<String> = [
        "com.apple.Spotlight",
        "com.raycast.macos",
        "com.alfredapp.Alfred",
        "com.runningwithcrayons.Alfred-3",
        "com.runningwithcrayons.Alfred"
    ]

    public static func isTerminalApp(bundleID: String) -> Bool {
        knownTerminalBundleIDs.contains(bundleID)
    }

    public static func isRecommendedDevTool(bundleID: String) -> Bool {
        if knownTerminalBundleIDs.contains(bundleID) || knownIDEBundleIDs.contains(bundleID) {
            return true
        }
        if bundleID.hasPrefix("com.jetbrains.") {
            return true
        }
        return false
    }

    public static func categorize(bundleID: String) -> AppCategory {
        if isRecommendedDevTool(bundleID: bundleID) {
            return .terminalAndIDE
        }
        if knownLauncherBundleIDs.contains(bundleID) {
            return .launcher
        }
        return .regular
    }

    public static func defaultSearchDirectories() -> [URL] {
        let homeApps = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Applications")
        return [
            URL(fileURLWithPath: "/Applications"),
            homeApps,
            URL(fileURLWithPath: "/System/Applications/Utilities"),
            URL(fileURLWithPath: "/System/Library/CoreServices/Spotlight.app").deletingLastPathComponent()
        ]
    }

    public static func scanInstalledApps(in searchDirectories: [URL]? = nil) async -> [ScannedApplication] {
        let dirs = searchDirectories ?? [
            URL(fileURLWithPath: "/Applications"),
            FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Applications"),
            URL(fileURLWithPath: "/System/Applications/Utilities")
        ]

        return await Task.detached(priority: .userInitiated) {
            var appsByBundleID: [String: ScannedApplication] = [:]
            let fm = FileManager.default

            for dir in dirs where fm.fileExists(atPath: dir.path) {
                collectApps(in: dir, depth: 0, maxDepth: 2, into: &appsByBundleID)
            }

            // Also check Spotlight.app explicitly
            let spotlightURL = URL(fileURLWithPath: "/System/Library/CoreServices/Spotlight.app")
            if fm.fileExists(atPath: spotlightURL.path),
               let app = inspectAppBundle(at: spotlightURL) {
                appsByBundleID[app.bundleID] = app
            }

            return appsByBundleID.values.sorted { lhs, rhs in
                if lhs.category != rhs.category {
                    return lhs.category < rhs.category
                }
                return lhs.displayName.localizedStandardCompare(rhs.displayName) == .orderedAscending
            }
        }.value
    }

    public static func inspectAppBundle(at appURL: URL) -> ScannedApplication? {
        let fm = FileManager.default
        let plistURL = appURL.appendingPathComponent("Contents/Info.plist")
        guard fm.fileExists(atPath: plistURL.path),
              let dict = NSDictionary(contentsOf: plistURL),
              let rawBundleID = dict["CFBundleIdentifier"] as? String else {
            return nil
        }
        let bundleID = rawBundleID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !bundleID.isEmpty else { return nil }

        var display = fm.displayName(atPath: appURL.path)
        if display.lowercased().hasSuffix(".app") {
            display = String(display.dropLast(4))
        }
        if display.isEmpty {
            display = (dict["CFBundleDisplayName"] as? String)
                ?? (dict["CFBundleName"] as? String)
                ?? appURL.deletingPathExtension().lastPathComponent
        }

        let category = categorize(bundleID: bundleID)
        let isTerm = isTerminalApp(bundleID: bundleID)
        return ScannedApplication(
            bundleID: bundleID,
            displayName: display,
            appPath: appURL.path,
            category: category,
            isTerminal: isTerm
        )
    }

    private static func collectApps(
        in directory: URL,
        depth: Int,
        maxDepth: Int,
        into dict: inout [String: ScannedApplication]
    ) {
        let fm = FileManager.default
        guard let items = try? fm.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: [.isDirectoryKey, .isPackageKey],
            options: [.skipsHiddenFiles]
        ) else {
            return
        }

        for item in items {
            if item.pathExtension.lowercased() == "app" {
                if let scanned = inspectAppBundle(at: item), dict[scanned.bundleID] == nil {
                    dict[scanned.bundleID] = scanned
                }
            } else if depth < maxDepth {
                var isDir: ObjCBool = false
                if fm.fileExists(atPath: item.path, isDirectory: &isDir), isDir.boolValue {
                    collectApps(in: item, depth: depth + 1, maxDepth: maxDepth, into: &dict)
                }
            }
        }
    }
}
