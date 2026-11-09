import SwiftUI
import ImageEditCore

#if !canImport(UIKit)

/// 裁剪框交互层（SwiftUI 版，供 macOS 构建；App 实际只在 iOS 运行）。
///
/// 拖动内部平移、拖角缩放，带三分线与压暗。几何计算走 `CropGeometry`，
/// 与 iOS 的 UIKit 层共用同一份实现。
struct CropHandles: View {
    @Binding var rect: CGRect

    private let lineWidth: CGFloat = 1.5
    /// 角命中半径与框内向外容差（归一化）。
    private let cornerHitRadius: CGFloat = 0.06
    private let moveSlop: CGFloat = 0.02

    @State private var workingRect: CGRect?

    private var displayed: CGRect { workingRect ?? rect }

    var body: some View {
        GeometryReader { proxy in
            let frame = CropGeometry.pixelRect(displayed, in: proxy.size)
            ZStack {
                dimming(in: proxy.size, around: frame)
                Rectangle()
                    .path(in: frame)
                    .stroke(Color.white, lineWidth: lineWidth)
                thirdsLines(in: frame)
                    .stroke(Color.white.opacity(0.35), lineWidth: 0.5)
                cornerHandles(in: frame)
            }
            .contentShape(Rectangle())
            .gesture(dragGesture(in: proxy.size))
        }
    }

    private func dimming(in bounds: CGSize, around frame: CGRect) -> some View {
        let dim = Color.black.opacity(0.45)
        let pieces = [
            CGRect(x: 0, y: 0, width: bounds.width, height: max(0, frame.minY)),
            CGRect(x: 0, y: frame.maxY, width: bounds.width, height: max(0, bounds.height - frame.maxY)),
            CGRect(x: 0, y: frame.minY, width: max(0, frame.minX), height: frame.height),
            CGRect(x: frame.maxX, y: frame.minY, width: max(0, bounds.width - frame.maxX), height: frame.height)
        ]
        return ZStack {
            ForEach(pieces.indices, id: \.self) { index in
                dim
                    .frame(width: pieces[index].width, height: pieces[index].height)
                    .position(x: pieces[index].midX, y: pieces[index].midY)
            }
        }
        .allowsHitTesting(false)
    }

    private func thirdsLines(in frame: CGRect) -> Path {
        var path = Path()
        for fraction in [1.0 / 3.0, 2.0 / 3.0] {
            path.move(to: CGPoint(x: frame.minX + frame.width * fraction, y: frame.minY))
            path.addLine(to: CGPoint(x: frame.minX + frame.width * fraction, y: frame.maxY))
            path.move(to: CGPoint(x: frame.minX, y: frame.minY + frame.height * fraction))
            path.addLine(to: CGPoint(x: frame.maxX, y: frame.minY + frame.height * fraction))
        }
        return path
    }

    private func cornerHandles(in frame: CGRect) -> some View {
        ForEach(Array(CropGeometry.Corner.allCases.enumerated()), id: \.offset) { _, corner in
            Circle()
                .frame(width: 10, height: 10)
                .foregroundStyle(Color.white)
                .position(CropGeometry.point(of: corner, in: frame))
                .allowsHitTesting(false)
        }
    }

    private func dragGesture(in size: CGSize) -> some Gesture {
        DragGesture(minimumDistance: 1)
            .onChanged { value in
                let current = workingRect ?? rect
                if workingRect == nil { workingRect = current }
                let dx = value.translation.width / max(size.width, 1)
                let dy = value.translation.height / max(size.height, 1)
                let start = CGPoint(
                    x: value.startLocation.x / max(size.width, 1),
                    y: value.startLocation.y / max(size.height, 1)
                )
                switch CropGeometry.drag(
                    at: start,
                    in: current,
                    cornerRadius: cornerHitRadius,
                    moveSlop: moveSlop
                ) {
                case .move:
                    workingRect = CropGeometry.moved(current, dx: dx, dy: dy)
                case .resize(let corner):
                    workingRect = CropGeometry.resized(current, corner: corner, dx: dx, dy: dy)
                case .none:
                    break
                }
            }
            .onEnded { _ in
                if let final = workingRect { rect = final }
                workingRect = nil
            }
    }
}

#endif
