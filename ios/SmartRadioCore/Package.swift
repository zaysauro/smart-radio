// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "SmartRadioCore",
    platforms: [.iOS(.v16), .macOS(.v13)],
    products: [.library(name: "SmartRadioCore", targets: ["SmartRadioCore"])],
    targets: [
        .target(name: "SmartRadioCore"),
        .testTarget(name: "SmartRadioCoreTests", dependencies: ["SmartRadioCore"])
    ]
)
