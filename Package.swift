// swift-tools-version: 5.9
import PackageDescription

/// rebind package definition.
let package: Package = .init(
    name: "Rebind",
    platforms: [.macOS(.v12)],
    products: [
        .executable(name: "rebind", targets: ["Rebind"])
    ],
    dependencies: [
        .package(url: "https://github.com/apple/swift-argument-parser", from: "1.5.0")
    ],
    targets: [
        .executableTarget(
            name: "Rebind",
            dependencies: [
                .product(name: "ArgumentParser", package: "swift-argument-parser")
            ],
            path: "Sources/Rebind",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("ApplicationServices"),
                .unsafeFlags([
                    "-Xlinker", "-sectcreate",
                    "-Xlinker", "__TEXT",
                    "-Xlinker", "__info_plist",
                    "-Xlinker", "Info.plist"
                ])
            ]
        ),
        .testTarget(
            name: "RebindTests",
            dependencies: ["Rebind"],
            path: "Tests/RebindTests"
        )
    ]
)
