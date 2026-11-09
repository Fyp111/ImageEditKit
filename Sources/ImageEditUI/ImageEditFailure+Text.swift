import Foundation
import ImageEditCore
import ZipVaneL10n

/// 会话失败的本地化文案。模型层只给枚举，翻译在这里发生。
extension ImageEditFailure {

    var message: String {
        switch self {
        case .loadFailed: return L10n.tr("图片读取失败")
        case .saveFailed: return L10n.tr("保存失败")
        }
    }
}
