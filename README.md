# ImageEditKit

面向 SwiftUI 的图片编辑能力包，包含纯 Swift 编辑引擎和开箱即用的编辑器界面。

## 平台

- iOS 17+
- macOS 14+

## 安装

```swift
dependencies: [
    .package(url: "https://github.com/fuyunpeng/ImageEditKit.git", from: "0.1.0")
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
