// swift-tools-version: 5.9
import PackageDescription

/// 图片编辑能力包：ImageEditCore 是纯 Swift 编辑引擎（状态模型 + 渲染管线），
/// ImageEditUI 是开箱即用的 SwiftUI 编辑器界面。两者都不依赖任何第三方库。
let package = Package(
    name: "ImageEditKit",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "ImageEditCore", targets: ["ImageEditCore"]),
        .library(name: "ImageEditUI", targets: ["ImageEditUI"]),
    ],
    dependencies: [
        .package(url: "https://github.com/fuyunpeng/ZipVaneL10n.git", from: "0.1.0"),
        .package(url: "https://github.com/fuyunpeng/AlertKit.git", from: "0.1.0"),
    ],
    targets: [
        .target(name: "ImageEditCore"),
        .target(
            name: "ImageEditUI",
            dependencies: [
                "ImageEditCore",
                .product(name: "ZipVaneL10n", package: "ZipVaneL10n"),
                .product(name: "AlertKit", package: "AlertKit"),
            ],
            path: "Sources/ImageEditUI"
        ),
        .testTarget(
            name: "ImageEditCoreTests",
            dependencies: ["ImageEditCore"],
            path: "Tests/ImageEditCoreTests"
        ),
    ]
)
