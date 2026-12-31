// swift-tools-version: 5.9
import PackageDescription

// Walktalk SwiftPM manifest.
//
// This exists to pull in WhisperKit (the on-device Whisper engine) so the
// local-first transcription path compiles and links. WhisperKit requires
// macOS 14+ and Apple Silicon for Neural Engine acceleration.
//
// Two supported ways to build the app:
//   1. Xcode: create an app target and add this repo's WhisperKit package
//      dependency, OR open the package and wrap it in an app target. This is
//      the recommended path because it produces a proper signed `.app` bundle
//      (Info.plist, entitlements, LSUIElement menu-bar app).
//   2. `swift build` for quick compile/type-check of the sources against
//      WhisperKit. Note this produces a bare executable, not an `.app`.
//
// The legacy `make` build (raw `swiftc`) still works for the CLOUD-only variant:
// there WhisperKit is not linked, `canImport(WhisperKit)` is false, and the app
// falls back to the cloud `TranscriptionService`.
let package = Package(
    name: "Walktalk",
    platforms: [
        .macOS(.v14)
    ],
    dependencies: [
        .package(url: "https://github.com/argmaxinc/WhisperKit.git", from: "0.9.0")
    ],
    targets: [
        .executableTarget(
            name: "Walktalk",
            dependencies: [
                .product(name: "WhisperKit", package: "WhisperKit")
            ],
            path: "Sources"
        ),
        .testTarget(
            name: "WalktalkTests",
            dependencies: ["Walktalk"],
            path: "Tests/WalktalkTests"
        )
    ]
)
