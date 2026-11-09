import SwiftUI
import ImageEditCore
import ZipVaneL10n

/// 编辑器底部工具条：旋转 / 翻转 / 裁剪 / 滤镜 / 调整。
///
/// 滤镜条以浮层形式挂在工具条上方，保持底部工具条位置不跳动。
struct ImageEditToolBar: View {

    let isFiltering: Bool
    @Binding var state: ImageEditState

    let onRotate: () -> Void
    let onFlip: () -> Void
    let onCrop: () -> Void
    let onToggleFilters: () -> Void
    let onAdjust: () -> Void

    var body: some View {
        HStack(spacing: 0) {
            tool(icon: "rotate.right", label: L10n.tr("旋转"), action: onRotate)
            tool(icon: "rectangle.portrait.rotate", label: L10n.tr("翻转"), action: onFlip)
            tool(icon: "crop.rotate", label: L10n.tr("裁剪"), action: onCrop)
            tool(icon: "camera.filters", label: L10n.tr("滤镜"), action: onToggleFilters)
            tool(icon: "slider.horizontal.3", label: L10n.tr("调整"), action: onAdjust)
        }
        .padding(.vertical, 8)
        .overlay(alignment: .top) {
            if isFiltering {
                FilterStrip(state: $state)
                    .frame(height: 92)
                    .offset(y: -96)
            }
        }
        .animation(.easeInOut(duration: 0.2), value: isFiltering)
    }

    private func tool(icon: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: icon)
                    .font(.system(size: 20, weight: .medium))
                    .frame(height: 24)
                Text(label)
                    .font(.system(size: 10, weight: .medium))
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.plain)
    }
}
