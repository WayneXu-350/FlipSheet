// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "FlipSheet",
    platforms: [.macOS("26.0")],
    products: [.executable(name: "FlipSheet", targets: ["FlipSheet"])],
    targets: [
        .executableTarget(
            name: "FlipSheet",
            path: "FlipSheet",
            exclude: ["AppIcon.icon", "Info.plist"],
            resources: [.process("Localizable.xcstrings"), .process("Assets.xcassets")],
            swiftSettings: [.swiftLanguageMode(.v5)]
        )
    ]
)