// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "DesktopVillage",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "VillageCore", targets: ["VillageCore"]),
        .executable(name: "VillageApp", targets: ["VillageApp"]),
    ],
    dependencies: [
        .package(url: "https://github.com/sparkle-project/Sparkle", from: "2.11.1"),
    ],
    targets: [
        .target(name: "VillageCore"),
        .target(
            name: "VillageResources",
            path: "Resources",
            exclude: ["Info.plist", "AppIcon.icns"],
            resources: [.copy("Art"), .copy("Fonts")]
        ),
        .executableTarget(
            name: "VillageApp",
            dependencies: [
                "VillageCore",
                "VillageResources",
                .product(name: "Sparkle", package: "Sparkle"),
            ],
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        .testTarget(name: "VillageCoreTests", dependencies: ["VillageCore"]),
        .testTarget(name: "VillageAppTests", dependencies: ["VillageApp"]),
    ]
)
