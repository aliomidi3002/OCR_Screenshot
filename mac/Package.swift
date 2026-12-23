// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "OCRScreenshot",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "ScreenText"),
        .executableTarget(name: "OCRScreenshot", dependencies: ["ScreenText"]),
        .testTarget(name: "ScreenTextTests", dependencies: ["ScreenText"]),
        .testTarget(name: "OCRScreenshotTests", dependencies: ["OCRScreenshot"]),
    ]
)
