import Foundation

/// 图片编辑器自己的调试启动参数登记表。
///
/// 视图里不写 `-zipvane…` 字面量（与 App 的 `LaunchArgs` 同一条规则）；
/// 字面量只出现在这里，视图只读语义化的布尔属性。
enum ImageEditDebugArgs {

    static let startsInCropMode = ProcessInfo.processInfo.arguments.contains("-zipvaneCrop")
}
