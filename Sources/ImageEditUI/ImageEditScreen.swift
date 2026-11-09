import SwiftUI
import ImageEditCore
import AlertKit
import ZipVaneL10n

/// 图片编辑器主界面（对齐系统相册编辑器的交互骨架）：
///
/// - 顶栏：`取消` + 撤销 + 标题 + `完成`（写回原文件）；
/// - 中部：实时渲染预览（降采样底图走同一条渲染管线，所见即所得）；
/// - 底部工具条：旋转 / 翻转 / 裁剪 / 滤镜 / 调整（亮度·对比度·饱和度）；
/// - 全程可撤销（状态历史栈）。
///
/// 会话状态、渲染与写回都在 `ImageEditSession`（ImageEditCore）；本文件
/// 只负责布局、模式切换与调用模型动作。
public struct ImageEditScreen: View {

    private let url: URL
    private let onSave: (() -> Void)?

    @State private var session: ImageEditSession?
    @State private var cropMode = false
    @State private var adjustMode = false
    @State private var loadFailed = false

    @Environment(\.dismiss) private var dismiss

    public init(url: URL, onSave: (() -> Void)? = nil) {
        self.url = url
        self.onSave = onSave
    }

    public var body: some View {
        Group {
            if let session {
                content(session)
            } else if loadFailed {
                fallback
            } else {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(Color.black.ignoresSafeArea())
                    .task { await load() }
            }
        }
        .preferredColorScheme(.dark)
    }

    private func content(_ session: ImageEditSession) -> some View {
        @Bindable var bindable = session
        return VStack(spacing: 0) {
            ImageEditTopBar(
                fileName: url.lastPathComponent,
                cropMode: cropMode,
                canUndo: session.canUndo,
                onCancel: { cancel(session) },
                onUndo: { withAnimation(.easeInOut(duration: 0.15)) { session.undo() } },
                onConfirm: { confirm(session) }
            )

            Spacer(minLength: 0)

            canvas(session)

            Spacer(minLength: 0)

            if adjustMode {
                AdjustPanel(state: $bindable.state) {
                    withAnimation { adjustMode = false }
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
            } else if cropMode {
                CropPanel(state: $bindable.state)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            } else {
                ImageEditToolBar(
                    isFiltering: session.showingFilters,
                    state: $bindable.state,
                    onRotate: { withAnimation(.easeInOut(duration: 0.2)) { session.rotate() } },
                    onFlip: { withAnimation(.easeInOut(duration: 0.2)) { session.flip() } },
                    onCrop: {
                        session.beginCropSession()
                        cropMode = true
                    },
                    onToggleFilters: { session.showingFilters.toggle() },
                    onAdjust: { adjustMode = true }
                )
            }
        }
        .background(Color.black.ignoresSafeArea())
        .animation(.easeInOut(duration: 0.2), value: adjustMode)
        .animation(.easeInOut(duration: 0.2), value: cropMode)
        .alertKitItem(isPresented: Binding(
            get: { session.failure != nil },
            set: { if !$0 { session.failure = nil } }
        )) {
            AlertItem.toast(session.failure?.message ?? "", severity: .info, position: .bottom)
        }
    }

    // MARK: - 画布

    @ViewBuilder
    private func canvas(_ session: ImageEditSession) -> some View {
        if cropMode {
            // 舞台底图未就绪时用占位符：回落到未旋转的 previewBase 会让
            // 用户在错误画布上拖框（坐标基准不一致）。
            if let stageBase = session.cropStageBase {
                CropStageView(base: stageBase, state: cropState(session))
                    .padding(.horizontal, 8)
            } else {
                ZStack {
                    ProgressView().tint(.white)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        } else {
            editKitImage(session.previewImage)
                .resizable()
                .scaledToFit()
                .padding(.horizontal, 8)
        }
    }

    private func cropState(_ session: ImageEditSession) -> Binding<ImageEditState> {
        Binding(get: { session.state }, set: { session.state = $0 })
    }

    // MARK: - 动作

    /// 裁剪模式下顶栏接管面板的取消/确认：只保留一组按钮。
    private func cancel(_ session: ImageEditSession) {
        if cropMode {
            withAnimation(.easeInOut(duration: 0.2)) {
                cropMode = false
                session.endCropSession(accept: false)
            }
        } else {
            session.discard()
            dismiss()
        }
    }

    private func confirm(_ session: ImageEditSession) {
        if cropMode {
            withAnimation(.easeInOut(duration: 0.2)) {
                cropMode = false
                session.endCropSession(accept: true)
            }
        } else {
            save(session)
        }
    }

    /// 解码下沉后台：HEIC / 48MP 首帧同步解码会卡主线程数百毫秒，
    /// `CGImage` 本身 Sendable，主线程只做会话装配。
    private func load() async {
        do {
            let url = self.url
            let image = try await Task.detached(priority: .userInitiated) {
                try ImageEditLoader.downsampledImage(
                    at: url,
                    maxPixel: ImageEditLoader.previewMaxPixel
                )
            }.value
            let created = ImageEditSession(url: url, base: image)
            session = created
            #if DEBUG
            // 调试钩子：直落裁剪模式（配合 -zipvaneAutoEdit）。
            if ImageEditDebugArgs.startsInCropMode {
                created.beginCropSession()
                cropMode = true
            }
            #endif
        } catch {
            loadFailed = true
        }
    }

    private func save(_ session: ImageEditSession) {
        guard !session.state.isUnchanged else {
            session.discard()
            dismiss()
            return
        }
        do {
            try session.save()
            onSave?()
            session.discard()
            dismiss()
        } catch {
            session.failure = .saveFailed
        }
    }

    private var fallback: some View {
        VStack(spacing: 12) {
            Image(systemName: "photo.badge.exclamationmark")
                .font(.system(size: 40))
                .foregroundStyle(.white.opacity(0.6))
            Text(ImageEditFailure.loadFailed.message)
                .font(.footnote)
                .foregroundStyle(.white.opacity(0.8))
            Button(L10n.tr("完成")) { dismiss() }
                .font(.body.weight(.semibold))
                .foregroundStyle(.yellow)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.black.ignoresSafeArea())
    }
}
