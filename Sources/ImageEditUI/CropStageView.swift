import SwiftUI
import ImageEditCore

/// 裁剪模式的舞台：底图 + 可拖拽的裁剪框。
///
/// 裁剪矩形用归一化坐标（0...1，原点左上），与 `ImageEditState.cropRect` 一致。
struct CropStageView: View {
    let base: CGImage
    @Binding var state: ImageEditState

    var body: some View {
        GeometryReader { proxy in
            let size = CropGeometry.fittingSize(
                image: CGSize(width: base.width, height: base.height),
                in: proxy.size
            )
            ZStack {
                editKitImage(base)
                    .resizable()
                    .scaledToFit()
                    .frame(width: size.width, height: size.height)

                interactionLayer
                    .frame(width: size.width, height: size.height)
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
    }

    /// iOS 走 UIKit 直操作层（拖动零 SwiftUI 参与）；macOS 保留 SwiftUI 实现。
    @ViewBuilder
    private var interactionLayer: some View {
        #if canImport(UIKit)
        CropOverlay(rect: $state.cropRect)
        #else
        CropHandles(rect: $state.cropRect)
        #endif
    }
}
