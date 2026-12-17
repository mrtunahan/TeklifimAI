// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "TeklifCore",
    platforms: [.iOS(.v17), .macOS(.v13)],
    products: [.library(name: "TeklifCore", targets: ["TeklifCore"])],
    targets: [
        .target(name: "TeklifCore"),
        .testTarget(name: "TeklifCoreTests", dependencies: ["TeklifCore"])
    ]
)
