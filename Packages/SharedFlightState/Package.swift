// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "SharedFlightState",
    platforms: [
        .iOS(.v16),
        .macOS(.v13),
        .watchOS(.v9),
    ],
    products: [
        .library(name: "SharedFlightState", targets: ["SharedFlightState"])
    ],
    targets: [
        .target(name: "SharedFlightState"),
        .testTarget(
            name: "SharedFlightStateTests",
            dependencies: ["SharedFlightState"]
        ),
    ]
)
