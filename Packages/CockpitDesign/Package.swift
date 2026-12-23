// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "CockpitDesign",
    platforms: [
        .iOS(.v16),
        .macOS(.v13),
        .watchOS(.v9),
    ],
    products: [
        .library(name: "CockpitDesign", targets: ["CockpitDesign"])
    ],
    targets: [
        .target(name: "CockpitDesign"),
        .testTarget(
            name: "CockpitDesignTests",
            dependencies: ["CockpitDesign"]
        ),
    ]
)
