// swift-tools-version: 6.2

import PackageDescription

let package = Package(
    name: "OWLMsg",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(name: "OWLMsgCore", targets: ["OWLMsgCore"]),
        .executable(name: "OWLMsg", targets: ["OWLMsg"])
    ],
    targets: [
        .target(name: "OWLMsgCore"),
        .executableTarget(
            name: "OWLMsg",
            dependencies: ["OWLMsgCore"],
            swiftSettings: [
                .swiftLanguageMode(.v5)
            ],
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("WebKit"),
                .linkedFramework("UserNotifications"),
                .linkedFramework("ServiceManagement")
            ]
        ),
        .testTarget(
            name: "OWLMsgCoreTests",
            dependencies: ["OWLMsgCore"]
        )
    ]
)
