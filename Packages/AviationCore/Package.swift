// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "AviationCore",
    platforms: [
        .iOS(.v16),
        .macOS(.v13),
        .watchOS(.v9),
    ],
    products: [
        .library(name: "AviationCore", targets: ["AviationCore"])
    ],
    targets: [
        .target(
            name: "AviationCore",
            resources: [.copy("Resources/airports.json")]
        ),
        .testTarget(
            name: "AviationCoreTests",
            dependencies: ["AviationCore"]
        ),
    ]
)
