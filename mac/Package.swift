// swift-tools-version:5.9
// Usage Tray for Claude Code, macOS version. Builds with the Command Line Tools alone (no Xcode project):
//   swift build -c release --package-path mac     (see harness/scripts-mac/build.sh for the .app bundle)
// No external packages (same rule as the Windows build: no added dependencies).
import PackageDescription

let package = Package(
    name: "ClaudeUsageTray",
    platforms: [.macOS(.v13)],
    targets: [
        // Foundation + Security only. No AppKit/SwiftUI, never writes to Claude Code's data.
        .target(name: "UsageCore", path: "Sources/UsageCore"),
        .executableTarget(name: "ClaudeUsageTray", dependencies: ["UsageCore"], path: "Sources/ClaudeUsageTray"),
        // Pixel comparison against harness/reference (gate G4).
        .executableTarget(name: "panel-measure", path: "Sources/PanelMeasure"),
        // Window geometry of the running app, for placement checks without screenshots.
        .executableTarget(name: "window-info", path: "Sources/WindowInfo"),
        .testTarget(name: "UsageCoreTests", dependencies: ["UsageCore"], path: "Tests/UsageCoreTests"),
    ]
)
