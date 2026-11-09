import CoreGraphics
import Foundation

/// 一次图片编辑的完整状态：几何变换（旋转/翻转/裁剪）+ 色彩调整 + 滤镜。
///
/// 状态是纯数据、可比较，方便 SwiftUI 驱动增量渲染；几何变换全部以
/// 「已旋转/翻转后的画布」为坐标系，裁剪用归一化矩形（0...1，原点左上），
/// 与屏幕坐标直觉一致，渲染器负责翻转到 CoreGraphics 的坐标系。
public struct ImageEditState: Sendable, Equatable {

    /// 顺时针 90° 的旋转次数（0...3）。
    public var quarterTurns: Int
    public var flipHorizontal: Bool
    public var flipVertical: Bool
    /// 归一化裁剪矩形，原点左上。
    public var cropRect: CGRect
    /// 亮度 -0.5...0.5（0 为原样）。
    public var brightness: Double
    /// 对比度 -0.5...0.5（0 为原样）。
    public var contrast: Double
    /// 饱和度 -0.5...0.5（0 为原样）。
    public var saturation: Double
    public var filter: ImageFilterPreset

    public init(
        quarterTurns: Int = 0,
        flipHorizontal: Bool = false,
        flipVertical: Bool = false,
        cropRect: CGRect = CGRect(x: 0, y: 0, width: 1, height: 1),
        brightness: Double = 0,
        contrast: Double = 0,
        saturation: Double = 0,
        filter: ImageFilterPreset = .original
    ) {
        self.quarterTurns = quarterTurns
        self.flipHorizontal = flipHorizontal
        self.flipVertical = flipVertical
        self.cropRect = cropRect
        self.brightness = brightness
        self.contrast = contrast
        self.saturation = saturation
        self.filter = filter
    }

    /// 不裁剪（整幅画面）的归一化矩形。
    public static let fullCropRect = CGRect(x: 0, y: 0, width: 1, height: 1)

    /// 与默认状态一致即「无修改」。
    public var isUnchanged: Bool { self == ImageEditState() }

    public var isRotatedOrFlipped: Bool {
        quarterTurns % 4 != 0 || flipHorizontal || flipVertical
    }
}

/// 内置滤镜档位。`ciFilterName` 为 nil 表示不加照片效果滤镜。
public enum ImageFilterPreset: String, CaseIterable, Sendable, Hashable {
    case original
    case mono
    case noir
    case chrome
    case fade
    case transfer

    public init(rawValue: String) {
        self = Self.allCases.first { $0.rawValue == rawValue } ?? .original
    }

    /// 供 UI 显示的本地化名称（键经由 ZipVaneL10n 表翻译）。
    public var displayNameKey: String {
        switch self {
        case .original: return "原图"
        case .mono: return "黑白"
        case .noir: return "夜色"
        case .chrome: return "鲜艳"
        case .fade: return "褪色"
        case .transfer: return "怀旧"
        }
    }

    var ciFilterName: String? {
        switch self {
        case .original: return nil
        case .mono: return "CIPhotoEffectMono"
        case .noir: return "CIPhotoEffectNoir"
        case .chrome: return "CIPhotoEffectChrome"
        case .fade: return "CIPhotoEffectFade"
        case .transfer: return "CIPhotoEffectTransfer"
        }
    }
}
