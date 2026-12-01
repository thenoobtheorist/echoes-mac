// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "EchoesMac",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(
            name: "EchoesMac",
            targets: ["EchoesMac"]
        )
    ],
    targets: [
        .executableTarget(
            name: "EchoesMac",
            path: "Sources/EchoesMac",
            linkerSettings: [
                .linkedFramework("IOBluetooth")
            ]
        )
    ]
)
