// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "GraphModelBenchmarks",
    platforms: [.macOS(.v14)],
    dependencies: [.package(path: "..")],
    targets: [
        .executableTarget(
            name: "GraphModelBenchmarks",
            dependencies: [.product(name: "GraphModel", package: "GraphModel")]
        ),
    ]
)
