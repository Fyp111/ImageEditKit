import SwiftUI
import ImageEditCore
import ZipVaneL10n

/// 裁剪模式底栏：比例快捷键。取消/确认由顶栏承担（避免出现两组按钮）。
struct CropPanel: View {
    @Binding var state: ImageEditState

    /// 比例档位：标题 + 宽高比（nil 为自由裁剪）。
    private static let presets: [(title: String, ratio: CGFloat?)] = [
        ("自由", nil),
        ("1:1", 1),
        ("4:3", 4.0 / 3.0),
        ("16:9", 16.0 / 9.0),
    ]

    var body: some View {
        HStack(spacing: 12) {
            ForEach(Array(Self.presets.enumerated()), id: \.offset) { _, preset in
                aspectButton(L10n.tr(preset.title)) {
                    preset.ratio.map { CropGeometry.aspectRect(ratio: $0) } ?? CropGeometry.freeRect
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
    }

    private func aspectButton(_ title: String, rect: @escaping () -> CGRect) -> some View {
        Button {
            withAnimation(.easeInOut(duration: 0.15)) {
                state.cropRect = rect()
            }
        } label: {
            Text(title)
                // 固定内在尺寸：胶囊不被挤压换行，所有档位同高。
                .lineLimit(1)
                .fixedSize()
                .font(.caption.weight(.medium))
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(Color.white.opacity(0.14), in: Capsule())
                .foregroundStyle(.white)
        }
        .buttonStyle(.plain)
    }
}
