import CoreGraphics
import Foundation
import Observation

/// 一次编辑会话的运行时状态：编辑状态 + 撤销栈 + 渲染管线 + 写回。
///
/// 这里放的是**模型**：谁在渲染、渲染到第几代、撤销栈有多深、裁剪会话
/// 何时开始/结束，全由它决定；UI 只读 `previewImage` / `cropStageBase`
/// 并调用动作方法。视图文件里不再出现 `@Observable` 类。
///
/// 渲染在后台线程完成并按「代数」丢弃过期帧：滑杆快速划过时只采纳最新
/// 一次结果，主线程只做一次赋值。
@MainActor
@Observable
public final class ImageEditSession {

    public let url: URL
    /// 降采样底图（预览渲染输入）。
    public let previewBase: CGImage

    /// 当前编辑状态。`didSet` 负责两件事：提交时压撤销栈、触发重渲染。
    /// 滑杆/裁剪框直接改这个值不会产生撤销点，只有 `commit` 路径会。
    public var state: ImageEditState {
        didSet {
            guard oldValue != state else { return }
            if isCommitting { history.append(oldValue) }
            rerender()
        }
    }

    public var showingFilters = false
    /// 保存/编码失败的原因；由视图映射成本地化文案呈现。
    public var failure: ImageEditFailure?

    /// 当前渲染结果（预览用）。
    public private(set) var previewImage: CGImage
    /// 裁剪舞台底图：已旋转/翻转 + 已滤镜、未裁剪。裁剪框坐标以这张
    /// 画布为基准，保证旋转后框与画面方向一致（导出走同一条管线）。
    public private(set) var cropStageBase: CGImage?

    public private(set) var canUndo = false

    private var history: [ImageEditState] = []
    private var isCommitting = false
    /// 裁剪会话进入时的状态快照（取消时还原）。
    private var cropSessionState: ImageEditState?
    /// 裁剪拖动期间挂起实时渲染：拖动只改 cropRect，主预览此时不可见，
    /// 每帧重跑整条渲染管线（旋转 + CI 滤镜 + 裁剪）是纯浪费。
    private var isLiveRenderingPaused = false
    /// 异步渲染的代数：只采纳最新一次渲染结果，丢弃过期帧。
    private var renderGeneration = 0

    public init(url: URL, base: CGImage) {
        self.url = url
        self.previewBase = base
        self.state = ImageEditState()
        self.previewImage = base
    }

    // MARK: - 裁剪会话

    /// 进入裁剪模式：挂起实时渲染并快照当前状态。
    public func beginCropSession() {
        guard cropSessionState == nil else { return }
        cropSessionState = state
        isLiveRenderingPaused = true
        // 舞台底图 = 当前管线去掉裁剪这一步。若已有裁剪，框会以旧位置
        // 显示在完整画布上，用户可以直接调整；坐标始终与导出一致。
        let base = previewBase
        let current = state
        Task.detached(priority: .userInitiated) {
            var stageState = current
            stageState.cropRect = ImageEditState.fullCropRect
            let image = ImageEditRenderer.render(base, state: stageState)
            await MainActor.run { [weak self] in
                self?.cropStageBase = image
            }
        }
    }

    /// 退出裁剪模式：`accept` 为 false 时还原进入前的状态（取消不生效）。
    public func endCropSession(accept: Bool) {
        guard let original = cropSessionState else { return }
        cropSessionState = nil
        isLiveRenderingPaused = false
        if !accept, state != original {
            // didSet 里会自动重渲染一次。
            state = original
        } else {
            rerender()
        }
    }

    // MARK: - 编辑动作

    public func rotate() {
        commit { $0.quarterTurns = ($0.quarterTurns + 1) % 4 }
    }

    public func flip() {
        commit { $0.flipHorizontal.toggle() }
    }

    public func undo() {
        guard let previous = history.popLast() else { return }
        canUndo = !history.isEmpty
        state = previous
    }

    /// 写回原文件：全分辨率原图走同一条管线渲染后编码。
    public func save() throws {
        try ImageEditWriter.write(state, of: url)
    }

    /// 放弃编辑（取消时清历史，防外部残留引用）。
    public func discard() {
        history.removeAll()
        canUndo = false
    }

    // MARK: - 内部

    private func commit(_ mutate: (inout ImageEditState) -> Void) {
        var next = state
        mutate(&next)
        guard next != state else { return }
        // isCommitting 让 didSet 把旧状态压进撤销栈。
        isCommitting = true
        state = next
        isCommitting = false
        canUndo = !history.isEmpty
    }

    private func rerender() {
        guard !isLiveRenderingPaused else { return }
        renderGeneration += 1
        let generation = renderGeneration
        let base = previewBase
        let state = state
        Task.detached(priority: .userInitiated) {
            let image = ImageEditRenderer.render(base, state: state)
            await MainActor.run { [weak self] in
                guard let self, generation == self.renderGeneration else { return }
                self.previewImage = image
            }
        }
    }
}

/// 会话可能出现的可呈现失败。文案由 UI 层翻译，模型层不带本地化字符串。
public enum ImageEditFailure: Sendable, Hashable {
    case loadFailed
    case saveFailed
}
