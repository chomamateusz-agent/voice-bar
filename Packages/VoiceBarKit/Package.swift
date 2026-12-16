// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "VoiceBarKit",
    defaultLocalization: "pl",
    platforms: [.iOS(.v18), .macOS(.v15)],
    products: [
        .library(name: "VoiceBarKit", targets: ["VoiceBarKit"]),
    ],
    targets: [
        .target(name: "VoiceBarKit"),
        .testTarget(name: "VoiceBarKitTests", dependencies: ["VoiceBarKit"]),
    ]
)
