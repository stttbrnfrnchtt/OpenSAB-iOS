// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "OpenSABCore",
    platforms: [
        .iOS(.v16),
        .macOS(.v13)
    ],
    products: [
        .library(
            name: "OpenSABCore",
            targets: ["OpenSABCore"]
        )
    ],
    targets: [
        .target(
            name: "OpenSABCore",
            path: "Sources/OpenSABCore"
        ),
        .testTarget(
            name: "OpenSABCoreTests",
            dependencies: ["OpenSABCore"],
            path: "Tests/OpenSABCoreTests"
        )
    ]
)
