// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "ARayStudioMCP",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "dogsc-mcp", targets: ["DogSCMCP"]),
    ],
    targets: [
        .target(
            name: "DogSCAgentProtocol",
            path: "Sources/DogSCAgentProtocol"
        ),
        .executableTarget(
            name: "DogSCMCP",
            dependencies: ["DogSCAgentProtocol"],
            path: "Sources/DogSCMCP",
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
    ],
    swiftLanguageModes: [.v6]
)
