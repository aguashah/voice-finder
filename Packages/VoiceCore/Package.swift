// swift-tools-version: 6.0
import PackageDescription

// Pure, UI-free logic: pitch detection, voice analysis, exercises, scoring, song matching.
// Kept in a package so it is unit-tested on macOS with `swift test` (no simulator needed).
let package = Package(
    name: "VoiceCore",
    platforms: [.iOS(.v18), .macOS(.v14)],
    products: [.library(name: "VoiceCore", targets: ["VoiceCore"])],
    targets: [
        .target(name: "VoiceCore", swiftSettings: [.swiftLanguageMode(.v5)]),
        .testTarget(name: "VoiceCoreTests", dependencies: ["VoiceCore"], swiftSettings: [.swiftLanguageMode(.v5)]),
    ]
)
