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
        .package(url: "https://github.com/sparkle-project/Sparkle", from: "2.6.0"),
    ],
    targets: [
        .target(name: "VillageCore"),
        .executableTarget(
            name: "VillageApp",
            dependencies: [
                "VillageCore",
                .product(name: "Sparkle", package: "Sparkle"),
            ],
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        .testTarget(name: "VillageCoreTests", dependencies: ["VillageCore"]),
    ]
)
