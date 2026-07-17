// swift-tools-version: 6.1

import PackageDescription

let package = Package(
    name: "SecretScreen",
    platforms: [
        .macOS(.v13),
    ],
    products: [
        .executable(name: "SecretScreen", targets: ["SecretScreen"]),
        .executable(name: "SecretScreenChecks", targets: ["SecretScreenChecks"]),
    ],
    targets: [
        .target(name: "SecretScreenCore"),
        .executableTarget(
            name: "SecretScreen",
            dependencies: ["SecretScreenCore"],
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("Carbon"),
                .linkedFramework("QuartzCore"),
                .linkedFramework("ServiceManagement"),
            ]
        ),
        .executableTarget(
            name: "SecretScreenChecks",
            dependencies: ["SecretScreenCore"]
        ),
    ]
)
