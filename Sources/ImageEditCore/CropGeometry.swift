import CoreGraphics

/// 裁剪框的几何运算：归一化坐标（0...1，原点左上）下的平移、缩放、命中判定
/// 与比例换算。
///
/// 这些是纯函数，与 UIKit / SwiftUI 无关，iOS 的 `UIView` 交互层和 macOS 的
/// SwiftUI 兜底层共用同一份实现——此前两个平台各抄一套，阈值与角判定顺序
/// 都不一致，改一处就会漏另一处。
public enum CropGeometry {

    /// 裁剪框的最小边长（归一化）。
    public static let minSize: CGFloat = 0.1
    /// 比例快捷键生成的最大边长。
    public static let defaultSide: CGFloat = 0.84
    /// 「自由」比例的内缩量。
    public static let defaultInset: CGFloat = 0.08

    /// 裁剪框的四个角（也是可拖动的把手）。
    public enum Corner: CaseIterable {
        case topLeft, topRight, bottomRight, bottomLeft

        /// 这个角在左侧（拖动它会改 minX，maxX 保持不动）。
        var dragsMinX: Bool { self == .topLeft || self == .bottomLeft }
        /// 这个角在上侧（拖动它会改 minY，maxY 保持不动）。
        var dragsMinY: Bool { self == .topLeft || self == .topRight }
    }

    /// 一次拖动的语义：在框内平移、抓住某个角缩放，或按下位置无效。
    public enum Drag: Equatable {
        case none
        case move
        case resize(Corner)
    }

    // MARK: - 结果矩形

    /// 自由比例（默认内缩）。
    public static var freeRect: CGRect {
        CGRect(
            x: defaultInset,
            y: defaultInset,
            width: 1 - defaultInset * 2,
            height: 1 - defaultInset * 2
        )
    }

    /// 以画面中心构造指定宽高比的最大矩形（`side` 为长边）。
    public static func aspectRect(ratio: CGFloat, side: CGFloat = defaultSide) -> CGRect {
        var width = side
        var height = side
        if ratio >= 1 {
            height = width / ratio
        } else {
            width = height * ratio
        }
        return CGRect(
            x: (1 - width) / 2,
            y: (1 - height) / 2,
            width: width,
            height: height
        )
    }

    // MARK: - 拖动结果

    /// 平移：整框移动，四条边都夹在 0...1 之间。
    public static func moved(_ rect: CGRect, dx: CGFloat, dy: CGFloat) -> CGRect {
        var next = rect
        next.origin.x = clamp(next.origin.x + dx, lower: 0, upper: 1 - next.width)
        next.origin.y = clamp(next.origin.y + dy, lower: 0, upper: 1 - next.height)
        return next
    }

    /// 角缩放：锚定对角，被拖的角跟随手指，边长夹在 `minSize`...剩余空间。
    public static func resized(_ rect: CGRect, corner: Corner, dx: CGFloat, dy: CGFloat) -> CGRect {
        var next = rect
        if corner.dragsMinX {
            next.origin.x = clamp(rect.origin.x + dx, lower: 0, upper: rect.maxX - minSize)
            next.size.width = rect.maxX - next.origin.x
        } else {
            next.size.width = clamp(rect.width + dx, lower: minSize, upper: 1 - rect.minX)
        }
        if corner.dragsMinY {
            next.origin.y = clamp(rect.origin.y + dy, lower: 0, upper: rect.maxY - minSize)
            next.size.height = rect.maxY - next.origin.y
        } else {
            next.size.height = clamp(rect.height + dy, lower: minSize, upper: 1 - rect.minY)
        }
        return next
    }

    // MARK: - 命中判定

    /// 按下位置的拖动语义。`location` 与 `rect` 都是归一化坐标；
    /// `cornerRadius` / `moveSlop` 是归一化后的容差（调用方按视图尺寸换算）。
    public static func drag(
        at location: CGPoint,
        in rect: CGRect,
        cornerRadius: CGFloat,
        moveSlop: CGFloat
    ) -> Drag {
        if let corner = nearestCorner(to: location, in: rect, within: cornerRadius) {
            return .resize(corner)
        }
        if rect.insetBy(dx: -moveSlop, dy: -moveSlop).contains(location) {
            return .move
        }
        return .none
    }

    /// 落在容差内的最近角。
    public static func nearestCorner(
        to location: CGPoint,
        in rect: CGRect,
        within radius: CGFloat
    ) -> Corner? {
        var best: (corner: Corner, distance: CGFloat)?
        for corner in Corner.allCases {
            let point = self.point(of: corner, in: rect)
            let distance = hypot(point.x - location.x, point.y - location.y)
            guard distance < radius else { continue }
            if best == nil || distance < best!.distance {
                best = (corner, distance)
            }
        }
        return best?.corner
    }

    /// 角在归一化矩形里的坐标。
    public static func point(of corner: Corner, in rect: CGRect) -> CGPoint {
        CGPoint(
            x: corner.dragsMinX ? rect.minX : rect.maxX,
            y: corner.dragsMinY ? rect.minY : rect.maxY
        )
    }

    // MARK: - 显示尺寸

    /// `scaledToFit` 后图片在容器里的实际显示尺寸。
    public static func fittingSize(image: CGSize, in container: CGSize) -> CGSize {
        guard image.width > 0, image.height > 0 else { return container }
        let ratio = min(container.width / image.width, container.height / image.height)
        return CGSize(width: image.width * ratio, height: image.height * ratio)
    }

    /// 归一化矩形换算到视图坐标。
    public static func pixelRect(_ rect: CGRect, in size: CGSize) -> CGRect {
        CGRect(
            x: rect.minX * size.width,
            y: rect.minY * size.height,
            width: rect.width * size.width,
            height: rect.height * size.height
        )
    }

    private static func clamp(_ value: CGFloat, lower: CGFloat, upper: CGFloat) -> CGFloat {
        // upper 可能小于 lower（矩形已顶到边界），此时取 lower 保证不退化成负尺寸。
        max(lower, min(value, max(lower, upper)))
    }
}
