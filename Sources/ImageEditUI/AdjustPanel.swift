import SwiftUI
import ImageEditCore
import ZipVaneL10n

/// 调整面板：亮度 / 对比度 / 饱和度三根 -0.5…0.5 的滑杆 + 重置。
///
/// 滑杆直接写 `ImageEditState`，不产生撤销点——一次拖动算一次调整，
/// 撤销回到进入面板前的状态。
struct AdjustPanel: View {

    @Binding var state: ImageEditState
    let onDone: () -> Void

    var body: some View {
        VStack(spacing: 10) {
            HStack {
                Text(L10n.tr("调整"))
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.white)
                Spacer()
                Button {
                    state.brightness = 0
                    state.contrast = 0
                    state.saturation = 0
                } label: {
                    Text(L10n.tr("重置"))
                        .font(.footnote)
                        .foregroundStyle(.yellow)
                }
                .buttonStyle(.plain)
                Button(L10n.tr("完成"), action: onDone)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.yellow)
                    .buttonStyle(.plain)
            }
            slider(L10n.tr("亮度"), value: $state.brightness)
            slider(L10n.tr("对比度"), value: $state.contrast)
            slider(L10n.tr("饱和度"), value: $state.saturation)
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
    }

    private func slider(_ title: String, value: Binding<Double>) -> some View {
        HStack(spacing: 12) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.white.opacity(0.8))
                .frame(width: 44, alignment: .leading)
            Slider(value: value, in: -0.5...0.5)
                .tint(.yellow)
        }
    }
}
