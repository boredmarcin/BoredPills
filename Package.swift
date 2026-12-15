// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "BoredPills",
    platforms: [.macOS(.v26)],
    targets: [
        .executableTarget(name: "BoredPills", path: "Sources/BoredPills")
    ]
)
