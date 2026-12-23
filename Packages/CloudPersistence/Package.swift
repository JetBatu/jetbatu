// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "CloudPersistence",
    platforms: [
        .iOS(.v16),
        .macOS(.v13),
        .watchOS(.v9),
    ],
    products: [
        .library(name: "CloudPersistence", targets: ["CloudPersistence"])
    ],
    targets: [
        .target(name: "CloudPersistence"),
        .testTarget(
            name: "CloudPersistenceTests",
            dependencies: ["CloudPersistence"]
        ),
    ]
)
