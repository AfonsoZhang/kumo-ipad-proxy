// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "KumoKit",
    platforms: [
        .iOS(.v17),
        .macOS(.v14),
    ],
    products: [
        .library(name: "KumoKit", targets: ["KumoKit"]),
    ],
    targets: [
        .target(
            name: "KumoKit",
            path: "Sources/KumoKit"
        ),
        .executableTarget(
            name: "KumoPreview",
            dependencies: ["KumoKit"],
            path: "Sources/KumoPreview"
        ),
        .executableTarget(
            name: "KumoDevTest",
            dependencies: ["KumoKit"],
            path: "Sources/KumoDevTest"
        ),
        .testTarget(
            name: "KumoKitTests",
            dependencies: ["KumoKit"],
            path: "Tests/KumoKitTests"
        ),
    ]
)
