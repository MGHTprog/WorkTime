// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "WorkTime",
    platforms: [.macOS(.v12)],
    products: [.executable(name: "WorkTime", targets: ["WorkTime"])],
    targets: [
        .executableTarget(name: "WorkTime")
    ]
)
