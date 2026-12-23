// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "AudioHaptics",
    platforms: [
        .iOS(.v16),
        .macOS(.v13),
        .watchOS(.v9),
    ],
    products: [
        .library(name: "AudioHaptics", targets: ["AudioHaptics"])
    ],
    targets: [
        .target(name: "AudioHaptics"),
        .testTarget(
            name: "AudioHapticsTests",
            dependencies: ["AudioHaptics"]
        ),
    ]
)
