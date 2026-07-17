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
    dependencies: [
        .package(
            url: "https://github.com/sparkle-project/Sparkle",
            exact: "2.9.4"
        ),
    ],
    targets: [
        .target(name: "SecretScreenCore"),
        .executableTarget(
            name: "SecretScreen",
            dependencies: [
                "SecretScreenCore",
                .product(name: "Sparkle", package: "Sparkle"),
            ],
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
