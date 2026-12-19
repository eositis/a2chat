// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "KokleStrings",
    platforms: [.macOS(.v14)],
    targets: [
        .target(
            name: "KokleStringsCore",
            path: "Sources/KokleStrings"
        ),
        .executableTarget(
            name: "KokleStrings",
            dependencies: ["KokleStringsCore"],
            path: "Sources/KokleApp"
        ),
        .executableTarget(
            name: "KokleStringsCheck",
            dependencies: ["KokleStringsCore"]
        ),
        .testTarget(
            name: "KokleStringsTests",
            dependencies: ["KokleStringsCore"]
        ),
    ]
)
