// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Clipmark",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(name: "Clipmark", path: "Sources/Clipmark")
    ]
)
