import SwiftUI
import ImageEditCore
import ZipVaneL10n

/// 滤镜选择条：缩略图实时走渲染管线（只应用滤镜项），横向滑动选择。
struct FilterStrip: View {
    @Binding var state: ImageEditState

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 14) {
                ForEach(ImageFilterPreset.allCases, id: \.rawValue) { preset in
                    filterCell(preset)
                }
            }
            .padding(.horizontal, 20)
        }
    }

    private func filterCell(_ preset: ImageFilterPreset) -> some View {
        Button {
            state.filter = preset
        } label: {
            VStack(spacing: 6) {
                thumbnail(preset)
                    .frame(width: 56, height: 56)
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .stroke(
                                state.filter == preset ? Color.yellow : Color.white.opacity(0.25),
                                lineWidth: state.filter == preset ? 2 : 1
                            )
                    )
                Text(L10n.tr(preset.displayNameKey))
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(state.filter == preset ? Color.yellow : Color.white.opacity(0.85))
            }
        }
        .buttonStyle(.plain)
    }

    private func thumbnail(_ preset: ImageFilterPreset) -> some View {
        FilterThumbnail(filter: preset)
    }
}

/// 单个滤镜缩略图：用一份小尺寸示例图渲染，避免反复处理大图。
/// 全部档位在首次访问时渲染一次并缓存——此前在 body 里实时跑 CIFilter，
/// 滤镜条可见期间任何状态变化都会在主线程重渲染 6 张缩略图。
private struct FilterThumbnail: View {
    let filter: ImageFilterPreset

    private static let sampleImage: CGImage? = {
        // 64×64 的渐变示例图，足够呈现滤镜的整体色调倾向。
        let width = 64, height = 64
        let context = CGContext(
            data: nil, width: width, height: height,
            bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )
        guard let context else { return nil }
        let colors = [
            CGColor(red: 0.95, green: 0.55, blue: 0.35, alpha: 1),
            CGColor(red: 0.35, green: 0.6, blue: 0.9, alpha: 1)
        ] as CFArray
        guard let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors, locations: [0, 1]) else {
            return nil
        }
        context.drawLinearGradient(
            gradient,
            start: CGPoint(x: 0, y: 0),
            end: CGPoint(x: width, y: height),
            options: []
        )
        return context.makeImage()
    }()

    /// 每个档位只渲染一次的静态缓存。
    private static let renderedSamples: [ImageFilterPreset: CGImage] = {
        guard let sample = sampleImage else { return [:] }
        var result: [ImageFilterPreset: CGImage] = [:]
        for preset in ImageFilterPreset.allCases {
            result[preset] = ImageEditRenderer.filtered(sample, state: ImageEditState(filter: preset))
        }
        return result
    }()

    var body: some View {
        Group {
            if let rendered = Self.renderedSamples[filter] {
                editKitImage(rendered)
                    .resizable()
                    .scaledToFill()
            } else {
                Color.gray.opacity(0.4)
            }
        }
    }
}
