// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "SessionManager",
    platforms: [.macOS(.v26)],
    products: [
        .executable(name: "SessionManager", targets: ["SessionManager"])
    ],
    targets: [
        .executableTarget(
            name: "SessionManager",
            path: "Sources/SessionManager",
            swiftSettings: [
                .swiftLanguageMode(.v6)
            ]
        ),
        .testTarget(
            name: "SessionManagerTests",
            dependencies: ["SessionManager"],
            path: "Tests/SessionManagerTests",
            resources: [.copy("Fixtures")],
            swiftSettings: [
                .swiftLanguageMode(.v6)
            ]
        )
    ]
)
