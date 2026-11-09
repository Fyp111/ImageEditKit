import CoreGraphics
import SwiftUI

#if canImport(UIKit)
import UIKit

/// 平台无关的预览图构造：包内统一用 `editKitImage(cgImage:)` 与
/// `PlatformImage(editKitCGImage:)`，不直接触碰 UIImage/NSImage。
func editKitImage(_ cg: CGImage) -> Image {
    Image(uiImage: UIImage(cgImage: cg))
}

typealias PlatformImage = UIImage

extension PlatformImage {
    convenience init(editKitCGImage cg: CGImage) {
        self.init(cgImage: cg)
    }

    var editKitCGImage: CGImage {
        // 底图恒由 CGImage 构造，cgImage 不会为 nil（CIImage 背景图除外）。
        cgImage!
    }
}

#elseif canImport(AppKit)
import AppKit

func editKitImage(_ cg: CGImage) -> Image {
    Image(nsImage: NSImage(cgImage: cg, size: NSSize(width: cg.width, height: cg.height)))
}

typealias PlatformImage = NSImage

extension PlatformImage {
    convenience init(editKitCGImage cg: CGImage) {
        self.init(cgImage: cg, size: NSSize(width: cg.width, height: cg.height))
    }

    var editKitCGImage: CGImage {
        // NSImage 的 cgImage 是方法，这里统一成属性；位图 NSImage 恒有返回。
        cgImage(forProposedRect: nil, context: nil, hints: nil)!
    }
}
#endif
