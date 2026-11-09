import CoreGraphics
import CoreImage
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// 编辑管线的渲染器：几何变换 → 色彩/滤镜 → 裁剪 → 编码。
///
/// 全部函数纯静态、无状态，可在后台线程调用；预览渲染与最终导出走同一条
/// 管线（预览用降采样底图，导出用原图），保证所见即所得。
public enum ImageEditRenderer {

    /// 共享 CI 上下文：复用 GPU 资源，避免每次渲染新建。
    private static let ciContext = CIContext()

    // MARK: - 管线

    /// 完整管线：方向 → 滤镜/色彩 → 裁剪。
    public static func render(_ image: CGImage, state: ImageEditState) -> CGImage {
        var output = oriented(image, state: state)
        output = filtered(output, state: state)
        output = cropped(output, cropRect: state.cropRect)
        return output
    }

    // MARK: - 几何

    /// 旋转 + 翻转。旋转以 90° 为步进，翻转在旋转后的坐标系上进行。
    public static func oriented(_ image: CGImage, state: ImageEditState) -> CGImage {
        let turns = ((state.quarterTurns % 4) + 4) % 4
        guard turns != 0 || state.flipHorizontal || state.flipVertical else { return image }

        let width = image.width
        let height = image.height
        // 旋转 90°/270° 后画布宽高互换。
        let swapSides = turns == 1 || turns == 3
        let canvasWidth = swapSides ? height : width
        let canvasHeight = swapSides ? width : height

        // 变换链最左侧的算子最后作用于像素：先拼翻转、再拼旋转，
        // 使翻转发生在「旋转后的画布」上——无论转了多少度，水平翻转
        // 始终是屏幕空间的左右镜像（与系统相册编辑器一致）。
        var transform = CGAffineTransform.identity
        if state.flipHorizontal {
            transform = transform.translatedBy(x: CGFloat(canvasWidth), y: 0).scaledBy(x: -1, y: 1)
        }
        if state.flipVertical {
            transform = transform.translatedBy(x: 0, y: CGFloat(canvasHeight)).scaledBy(x: 1, y: -1)
        }
        switch turns {
        // 顺时针 90°：原图左上角落到画布右上角。
        case 1: transform = transform.translatedBy(x: 0, y: CGFloat(canvasHeight)).rotated(by: -.pi / 2)
        case 2: transform = transform.translatedBy(x: CGFloat(width), y: CGFloat(height)).rotated(by: .pi)
        // 三次顺时针（= 逆时针 90°）：原图左上角落到画布左下角。
        case 3: transform = transform.translatedBy(x: CGFloat(canvasWidth), y: 0).rotated(by: .pi / 2)
        default: break
        }

        guard let context = CGContext(
            data: nil,
            width: canvasWidth,
            height: canvasHeight,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return image }
        context.concatenate(transform)
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        return context.makeImage() ?? image
    }

    // MARK: - 色彩与滤镜

    public static func filtered(_ image: CGImage, state: ImageEditState) -> CGImage {
        let needsColorControls = state.brightness != 0 || state.contrast != 0 || state.saturation != 0
        guard needsColorControls || state.filter.ciFilterName != nil else { return image }

        var ciImage = CIImage(cgImage: image)
        if let effectName = state.filter.ciFilterName, let effect = CIFilter(name: effectName) {
            effect.setValue(ciImage, forKey: kCIInputImageKey)
            ciImage = effect.outputImage ?? ciImage
        }
        if needsColorControls, let controls = CIFilter(name: "CIColorControls") {
            controls.setValue(ciImage, forKey: kCIInputImageKey)
            controls.setValue(Float(state.brightness), forKey: kCIInputBrightnessKey)
            // 界面上的 0 是原样，对应 CI 的中性值 1。
            controls.setValue(Float(1.0 + state.contrast), forKey: kCIInputContrastKey)
            controls.setValue(Float(1.0 + state.saturation), forKey: kCIInputSaturationKey)
            ciImage = controls.outputImage ?? ciImage
        }
        return ciContext.createCGImage(ciImage, from: ciImage.extent) ?? image
    }

    // MARK: - 裁剪

    /// 归一化矩形（原点左上）裁剪；空矩形或越界时原样返回。
    public static func cropped(_ image: CGImage, cropRect: CGRect) -> CGImage {
        let rect = cropRect.intersection(CGRect(x: 0, y: 0, width: 1, height: 1))
        guard !rect.isNull, rect.width > 0.001, rect.height > 0.001 else { return image }
        // cgImage.cropping(to:) 的像素矩形原点就在左上（实验已验证），
        // 与 UI 归一化坐标（原点左上）同向，直接映射，无需翻转 y。
        let pixelRect = CGRect(
            x: round(rect.minX * CGFloat(image.width)),
            y: round(rect.minY * CGFloat(image.height)),
            width: round(rect.width * CGFloat(image.width)),
            height: round(rect.height * CGFloat(image.height))
        )
        return image.cropping(to: pixelRect) ?? image
    }

    // MARK: - 编码

    /// 按原文件扩展名编码：png/gif 保留为 PNG，其余（jpg/heic/webp…）转 JPEG。
    /// 透明通道在 JPEG 下铺白底，避免存成黑底。
    public static func encode(_ image: CGImage, fileExtension: String) -> Data? {
        let ext = fileExtension.lowercased()
        let asPNG = ext == "png" || ext == "gif"
        if !asPNG, hasAlpha(image), let flattened = flatteningOnWhite(image) {
            return encodedData(flattened, type: .jpeg)
        }
        return encodedData(image, type: asPNG ? .png : .jpeg)
    }

    /// CGImage 没有 alphaMode 属性，用位图信息判断是否带透明通道。
    private static func hasAlpha(_ image: CGImage) -> Bool {
        let info = image.alphaInfo
        return info == .premultipliedLast || info == .premultipliedFirst
            || info == .last || info == .first
    }

    private static func encodedData(_ image: CGImage, type: UTType) -> Data? {
        let output = NSMutableData()
        let identifier = type.identifier as CFString
        guard let destination = CGImageDestinationCreateWithData(output, identifier, 1, nil) else {
            return nil
        }
        CGImageDestinationAddImage(destination, image, nil)
        guard CGImageDestinationFinalize(destination) else { return nil }
        return output as Data
    }

    private static func flatteningOnWhite(_ image: CGImage) -> CGImage? {
        let context = CGContext(
            data: nil,
            width: image.width,
            height: image.height,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
        )
        context?.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
        context?.fill(CGRect(x: 0, y: 0, width: image.width, height: image.height))
        context?.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        return context?.makeImage()
    }
}
