// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "ClaudeSessions",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "SessionsCore"),
        .executableTarget(name: "ClaudeSessions", dependencies: ["SessionsCore"]),
        .testTarget(name: "SessionsCoreTests", dependencies: ["SessionsCore"]),
    ]
)
