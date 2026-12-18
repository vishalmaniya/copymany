// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "CopyMany",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(name: "CopyMany", path: "Sources/CopyMany"),
        .testTarget(name: "CopyManyTests", dependencies: ["CopyMany"], path: "Tests/CopyManyTests"),
    ]
)
