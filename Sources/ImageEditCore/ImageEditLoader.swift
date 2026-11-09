import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// 底图加载：预览用降采样（省内存、渲染快），导出用全分辨率。
/// 两次加载走同一解码源，保证预览与最终输出一致。
public enum ImageEditLoader {

    /// 预览降采样的目标像素：屏幕显示分辨率约 1200px，1600 已有裕量，
    /// 更大只浪费渲染时间。预览与导出的分辨率差异由渲染管线保证一致。
    public static let previewMaxPixel = 1600

    public enum LoadError: LocalizedError {
        case unreadable

        public var errorDescription: String? { "无法读取图片" }
    }

    /// 降采样加载（kCGImageSourceThumbnailMaxPixelSize）。
    public static func downsampledImage(at url: URL, maxPixel: Int) throws -> CGImage {
        try image(at: url, maxPixel: maxPixel)
    }

    /// 全分辨率加载。
    public static func fullImage(at url: URL) throws -> CGImage {
        try image(at: url, maxPixel: nil)
    }

    private static func image(at url: URL, maxPixel: Int?) throws -> CGImage {
        let source = CGImageSourceCreateWithURL(url as CFURL, nil)
        guard let source else { throw LoadError.unreadable }

        var options: [CFString: Any] = [
            kCGImageSourceShouldCache: false,
            // EXIF 方向变换两条路径都要应用：预览（降采样）与导出（全分辨率）
            // 若不一致，带方向元数据的照片裁剪区域会整体错位、保存后方向丢失。
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
        ]
        // 不指定 maxPixel 时缩略图默认取图像全尺寸，即无损全分辨率。
        if let maxPixel {
            options[kCGImageSourceThumbnailMaxPixelSize] = maxPixel
        }
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
        else { throw LoadError.unreadable }
        return image
    }
}
