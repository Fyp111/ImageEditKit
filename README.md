# ImageEditKit

[![CI](https://github.com/Fyp111/ImageEditKit/actions/workflows/ci.yml/badge.svg)](https://github.com/Fyp111/ImageEditKit/actions/workflows/ci.yml)

面向 SwiftUI 的图片编辑能力包，包含纯 Swift 编辑引擎和开箱即用的编辑器界面。

## 定位（先看这里）

- **一句话**：ZipVane 的**图片编辑插件**——裁剪、参数调整、滤镜，附带可直接嵌入的编辑器界面。
- **它解决什么**：把图片编辑拆成纯逻辑的 `ImageEditCore`（状态模型 + 渲染管线 + 导入导出）和可复用的 `ImageEditUI`（工具栏、裁剪、滤镜面板），单独接入别的 App 也能用。
- **在体系中的位置**：能力层，**相对独立**——不依赖归档引擎，只依赖 `ZipVaneL10n` 和 `AlertKit`（错误提示）；目前未被 `ZipVaneKit` 直接聚合。
- **什么时候用**：需要让用户对图片做裁剪、调色、加滤镜并导出时。
- **什么时候不用**：只想看图（用 `ZipVanePreview`）、处理压缩包或其他文件类型。
- **体系全图**：见 [ZipVaneKit 的整套体系地图](https://github.com/Fyp111/ZipVaneKit#整套体系地图)。

## 平台

- iOS 17+
- macOS 14+

## 安装

```swift
dependencies: [
    .package(url: "https://github.com/Fyp111/ImageEditKit.git", from: "0.1.0")
]
```

## 产品

| Product | 说明 |
| --- | --- |
| `ImageEditCore` | 图片编辑状态模型与渲染管线 |
| `ImageEditUI` | 可直接嵌入的 SwiftUI 图片编辑器 |

## 依赖

- `ZipVaneL10n`
- `AlertKit`

## 测试

```bash
swift test
```
