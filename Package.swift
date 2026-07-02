// swift-tools-version: 5.10

import PackageDescription

let package = Package(
    name: "CmdTab",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "CmdTabCore",
            targets: ["CmdTabCore"]
        ),
        .executable(
            name: "CmdTab",
            targets: ["CmdTabApp"]
        )
    ],
    targets: [
        .target(
            name: "CmdTabCore"
        ),
        .executableTarget(
            name: "CmdTabApp",
            dependencies: ["CmdTabCore"]
        ),
        .testTarget(
            name: "CmdTabCoreTests",
            dependencies: ["CmdTabCore"]
        )
    ]
)
