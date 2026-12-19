// swift-tools-version: 5.9
import PackageDescription
let package = Package(
    name: "TunnelBar", platforms: [.macOS(.v14)],
    products: [.executable(name: "TunnelBar", targets: ["TunnelBar"])],
    targets: [
        .target(name: "TunnelCore"),
        .executableTarget(name: "TunnelBar", dependencies: ["TunnelCore"], resources: [.process("Resources")]),
        .testTarget(name: "TunnelCoreTests", dependencies: ["TunnelCore"]),
        .testTarget(name: "TunnelBarTests", dependencies: ["TunnelBar", "TunnelCore"])
    ]
)
