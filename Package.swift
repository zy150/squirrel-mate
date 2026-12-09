// swift-tools-version: 6.0
import PackageDescription
import Foundation

let cltFrameworks = "/Library/Developer/CommandLineTools/Library/Developer/Frameworks"
let cltUsrLib = "/Library/Developer/CommandLineTools/Library/Developer/usr/lib"
let cltTestingPlugin = "/Library/Developer/CommandLineTools/usr/lib/swift/host/plugins/testing"

var testSwiftSettings: [SwiftSetting] = []
var testLinkerSettings: [LinkerSetting] = []

if FileManager.default.fileExists(atPath: "\(cltFrameworks)/Testing.framework") {
    testSwiftSettings.append(.unsafeFlags([
        "-F", cltFrameworks,
        "-plugin-path", cltTestingPlugin
    ]))
    testLinkerSettings.append(.unsafeFlags([
        "-F", cltFrameworks,
        "-L", cltUsrLib,
        "-Xlinker", "-rpath", "-Xlinker", cltFrameworks,
        "-Xlinker", "-rpath", "-Xlinker", cltUsrLib
    ]))
}

let package = Package(
    name: "SquirrelMate",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(name: "SquirrelMateCore", targets: ["SquirrelMateCore"]),
        .executable(name: "SquirrelMate", targets: ["SquirrelMate"])
    ],
    targets: [
        .target(
            name: "SquirrelMateCore",
            path: "Sources/SquirrelMateCore"
        ),
        .executableTarget(
            name: "SquirrelMate",
            dependencies: ["SquirrelMateCore"],
            path: "Sources/SquirrelMate"
        ),
        .testTarget(
            name: "SquirrelMateTests",
            dependencies: ["SquirrelMateCore"],
            path: "Tests/SquirrelMateTests",
            swiftSettings: testSwiftSettings,
            linkerSettings: testLinkerSettings
        )
    ]
)
