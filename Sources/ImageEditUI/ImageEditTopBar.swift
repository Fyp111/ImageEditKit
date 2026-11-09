import SwiftUI
import ZipVaneL10n

/// 编辑器顶栏：取消 / 撤销 / 标题 / 完成。
///
/// 裁剪模式下顶栏接管面板的取消与确认，标题位改显「裁剪」——全屏只留
/// 一组按钮，避免顶栏与面板两套确认逻辑并存。
struct ImageEditTopBar: View {

    let fileName: String
    let cropMode: Bool
    let canUndo: Bool
    let onCancel: () -> Void
    let onUndo: () -> Void
    let onConfirm: () -> Void

    var body: some View {
        HStack {
            Button(action: onCancel) {
                Text(L10n.tr("取消"))
                    .font(.body.weight(.regular))
                    .foregroundStyle(.white)
            }
            .buttonStyle(.plain)

            Spacer()

            if cropMode {
                Text(L10n.tr("裁剪"))
                    .font(.footnote.weight(.medium))
                    .foregroundStyle(.white.opacity(0.9))
            } else {
                if canUndo {
                    Button(action: onUndo) {
                        Image(systemName: "arrow.uturn.backward.circle")
                            .font(.system(size: 18, weight: .medium))
                            .foregroundStyle(.white)
                    }
                    .buttonStyle(.plain)
                    .padding(.trailing, 12)
                }

                Text(fileName)
                    .font(.footnote.weight(.medium))
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .foregroundStyle(.white.opacity(0.9))
                    .frame(maxWidth: 150)
            }

            Spacer()

            Button(action: onConfirm) {
                Text(L10n.tr("完成"))
                    .font(.body.weight(.semibold))
                    .foregroundStyle(Color.yellow)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 10)
    }
}
