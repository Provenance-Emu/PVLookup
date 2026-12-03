// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "ReleaseConsumer",
    platforms: [.macOS(.v14)],
    dependencies: [.package(name: "PVLookup", path: "../..")],
    targets: [
        .executableTarget(name: "ReleaseConsumer", dependencies: [
            .product(name: "PVLookup", package: "PVLookup")
        ])
    ]
)
