import CoreGraphics
import Foundation

/// 编辑结果写回：全分辨率原图按当前状态重渲染，再按原扩展名编码落盘。
///
/// 写盘只发生在这里——视图层与 UI 包里不再出现 `Data.write(to:)`。
public enum ImageEditWriter {

    public enum WriteError: LocalizedError {
        case encodingFailed

        public var errorDescription: String? { "图片编码失败" }
    }

    /// 覆盖写回 `url` 本身（保持同名同格式，外部引用不失效）。
    public static func write(_ state: ImageEditState, of url: URL) throws {
        let full = try ImageEditLoader.fullImage(at: url)
        let rendered = ImageEditRenderer.render(full, state: state)
        guard let data = ImageEditRenderer.encode(rendered, fileExtension: url.pathExtension) else {
            throw WriteError.encodingFailed
        }
        try data.write(to: url, options: .atomic)
    }
}
