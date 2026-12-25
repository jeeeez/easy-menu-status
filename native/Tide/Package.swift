// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Tide",
    platforms: [
        .macOS(.v13),
    ],
    products: [
        .executable(name: "Tide", targets: ["Tide"]),
    ],
    targets: [
        .executableTarget(
            name: "Tide",
            path: "Sources/Tide",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI"),
                .linkedFramework("WebKit"),
                .linkedFramework("Carbon"),
                .linkedFramework("CoreServices"),
                .linkedFramework("ImageIO"),
                .linkedFramework("UniformTypeIdentifiers"),
            ]
        ),
    ]
)
