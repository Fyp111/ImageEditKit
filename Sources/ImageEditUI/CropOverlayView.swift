import SwiftUI
import ImageEditCore

#if canImport(UIKit)
import UIKit

/// 裁剪框交互层（UIViewRepresentable）：拖动全程直接操作 CALayer，
/// 不经过 SwiftUI 的「手势 → @State → diff」管线，松手才把结果写回模型。
/// 这是拖动丝滑的最终兜底，与 `ZoomableImageView` 的技术路线一致。
///
/// 几何计算全部委托 `CropGeometry`（ImageEditCore），这里只做坐标换算与
/// 图层排版。
struct CropOverlay: UIViewRepresentable {
    @Binding var rect: CGRect

    func makeCoordinator() -> Coordinator { Coordinator(rect: $rect) }

    func makeUIView(context: Context) -> CropOverlayUIView {
        let view = CropOverlayUIView()
        view.onCommit = { context.coordinator.rect.wrappedValue = $0 }
        view.externalRect = rect
        return view
    }

    func updateUIView(_ view: CropOverlayUIView, context: Context) {
        // 外部变化（比例按钮）同步进层树；拖动中不覆盖手势结果。
        view.externalRect = rect
    }

    final class Coordinator {
        let rect: Binding<CGRect>
        init(rect: Binding<CGRect>) { self.rect = rect }
    }
}

/// 承载裁剪框的 UIKit 视图：4 块压暗层 + 边框 + 三分线 + 角点，全部是
/// CALayer，拖动时只改 frame/path。坐标为归一化矩形（原点左上）。
final class CropOverlayUIView: UIView {

    var onCommit: ((CGRect) -> Void)?

    /// 外部（比例按钮）设置的归一化矩形；拖动中忽略。
    var externalRect: CGRect = CropGeometry.freeRect {
        didSet {
            guard !isDragging, externalRect != displayedRect else { return }
            setRect(externalRect)
        }
    }

    private var displayedRect = CropGeometry.freeRect
    private var isDragging = false
    private var dragMode: CropGeometry.Drag = .none
    private var dragStartRect = CGRect.zero

    /// 命中容差：角 30pt、框内向外 12pt，按视图短边换算成归一化比例。
    private let cornerHitPoints: CGFloat = 30
    private let moveSlopPoints: CGFloat = 12

    private var dimLayers: [CALayer] = []
    private let borderLayer = CAShapeLayer()
    private let thirdsLayer = CAShapeLayer()
    private var cornerLayers: [CALayer] = []

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = true
        backgroundColor = .clear

        for _ in 0..<4 {
            let dim = CALayer()
            dim.backgroundColor = UIColor(white: 0, alpha: 0.45).cgColor
            dim.isHidden = true
            dimLayers.append(dim)
            layer.addSublayer(dim)
        }

        borderLayer.strokeColor = UIColor.white.cgColor
        borderLayer.fillColor = UIColor.clear.cgColor
        borderLayer.lineWidth = 1.5
        borderLayer.isHidden = true
        layer.addSublayer(borderLayer)

        thirdsLayer.strokeColor = UIColor.white.withAlphaComponent(0.35).cgColor
        thirdsLayer.fillColor = UIColor.clear.cgColor
        thirdsLayer.lineWidth = 0.5
        thirdsLayer.isHidden = true
        layer.addSublayer(thirdsLayer)

        for _ in 0..<4 {
            let dot = CALayer()
            dot.backgroundColor = UIColor.white.cgColor
            dot.cornerRadius = 5
            dot.isHidden = true
            cornerLayers.append(dot)
            layer.addSublayer(dot)
        }

        addGestureRecognizer(UIPanGestureRecognizer(target: self, action: #selector(handlePan(_:))))
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override func layoutSubviews() {
        super.layoutSubviews()
        layoutLayers()
    }

    // MARK: - 矩形与层

    private func setRect(_ rect: CGRect) {
        displayedRect = rect.intersection(ImageEditState.fullCropRect)
        layoutLayers()
    }

    private func layoutLayers() {
        let size = bounds.size
        guard size.width > 1, size.height > 1 else { return }
        // 关键：禁用 CALayer 隐式动画，否则每次 frame/path/position 更新
        // 都被默认加 0.25s 动画，拖动时框会滞后于手指（延迟反应的根因）。
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }

        let frame = CropGeometry.pixelRect(displayedRect, in: size)

        // 框外压暗：上下左右四块普通矩形，无离屏合成。
        let pieces = [
            CGRect(x: 0, y: 0, width: size.width, height: max(0, frame.minY)),
            CGRect(x: 0, y: frame.maxY, width: size.width, height: max(0, size.height - frame.maxY)),
            CGRect(x: 0, y: frame.minY, width: max(0, frame.minX), height: frame.height),
            CGRect(x: frame.maxX, y: frame.minY, width: max(0, size.width - frame.maxX), height: frame.height)
        ]
        for (index, piece) in pieces.enumerated() {
            dimLayers[index].isHidden = piece.isEmpty
            dimLayers[index].frame = piece
        }

        borderLayer.isHidden = false
        borderLayer.path = UIBezierPath(rect: frame).cgPath

        let thirds = UIBezierPath()
        for fraction in [1.0 / 3.0, 2.0 / 3.0] {
            thirds.move(to: CGPoint(x: frame.minX + frame.width * fraction, y: frame.minY))
            thirds.addLine(to: CGPoint(x: frame.minX + frame.width * fraction, y: frame.maxY))
            thirds.move(to: CGPoint(x: frame.minX, y: frame.minY + frame.height * fraction))
            thirds.addLine(to: CGPoint(x: frame.maxX, y: frame.minY + frame.height * fraction))
        }
        thirdsLayer.isHidden = false
        thirdsLayer.path = thirds.cgPath

        for (index, corner) in CropGeometry.Corner.allCases.enumerated() {
            cornerLayers[index].isHidden = false
            cornerLayers[index].bounds = CGRect(x: 0, y: 0, width: 10, height: 10)
            cornerLayers[index].position = CropGeometry.point(of: corner, in: frame)
        }
    }

    // MARK: - 手势

    @objc private func handlePan(_ gesture: UIPanGestureRecognizer) {
        let translation = gesture.translation(in: self)
        let scale = max(min(bounds.width, bounds.height), 1)

        switch gesture.state {
        case .began:
            isDragging = true
            dragStartRect = displayedRect
            let location = gesture.location(in: self)
            dragMode = CropGeometry.drag(
                at: CGPoint(x: location.x / max(bounds.width, 1), y: location.y / max(bounds.height, 1)),
                in: displayedRect,
                cornerRadius: cornerHitPoints / scale,
                moveSlop: moveSlopPoints / scale
            )

        case .changed:
            let dx = translation.x / max(bounds.width, 1)
            let dy = translation.y / max(bounds.height, 1)
            switch dragMode {
            case .move:
                setRect(CropGeometry.moved(dragStartRect, dx: dx, dy: dy))
            case .resize(let corner):
                setRect(CropGeometry.resized(dragStartRect, corner: corner, dx: dx, dy: dy))
            case .none:
                break
            }

        case .ended, .cancelled, .failed:
            guard isDragging else { return }
            isDragging = false
            dragMode = .none
            onCommit?(displayedRect)

        default:
            break
        }
    }
}

#endif
