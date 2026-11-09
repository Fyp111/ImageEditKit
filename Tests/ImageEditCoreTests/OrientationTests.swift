import CoreGraphics
import ImageEditCore
import XCTest

/// 旋转/翻转/裁剪的像素级回归测试。
/// 用 4×2 测试图（左上红、右上绿、左下蓝、右下黄），断言各变换后
/// 角点颜色的落位，锁死「顺时针」语义与「屏幕空间翻转」语义。
final class OrientationTests: XCTestCase {

    // MARK: - 测试底图

    /// 4×2，视觉四角：左上红、右上绿、左下蓝、右下黄（中间灰，避免误判）。
    /// 用原始字节直接构造，避免色彩空间转换引入的通道偏移。
    private func makeTestImage() throws -> CGImage {
        let width = 4, height = 2
        let rows: [[RGB]] = [
            [.red, .gray, .gray, .green],
            [.blue, .gray, .gray, .yellow],
        ]
        var data = Data()
        for row in rows {
            for color in row {
                data.append(contentsOf: [color.r, color.g, color.b, 255])
            }
        }
        let provider = try CGDataProvider(data: data as CFData).unwrap()
        return try CGImage(
            width: width, height: height,
            bitsPerComponent: 8, bitsPerPixel: 32,
            bytesPerRow: width * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
            provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent
        ).unwrap()
    }

    // MARK: - 断言工具

    private struct RGB: Equatable, CustomStringConvertible {
        var r: UInt8, g: UInt8, b: UInt8
        var description: String { "RGB(\(r),\(g),\(b))" }
        static let red = RGB(r: 255, g: 0, b: 0)
        static let green = RGB(r: 0, g: 255, b: 0)
        static let blue = RGB(r: 0, g: 0, b: 255)
        static let yellow = RGB(r: 255, g: 255, b: 0)
        static let gray = RGB(r: 77, g: 77, b: 77)

        /// 灰色经取整/色彩空间转换会有 ±1~2 的抖动，比较放宽容差。
        func isClose(to other: RGB, tolerance: UInt8 = 4) -> Bool {
            abs(Int(r) - Int(other.r)) <= Int(tolerance)
                && abs(Int(g) - Int(other.g)) <= Int(tolerance)
                && abs(Int(b) - Int(other.b)) <= Int(tolerance)
        }
    }

    /// 读出像素颜色，按视觉行（自上而下）排列。
    private func colors(of image: CGImage) -> [[RGB]] {
        let width = image.width, height = image.height
        var buffer = [UInt8](repeating: 0, count: width * height * 4)
        let context = CGContext(
            data: &buffer, width: width, height: height,
            bitsPerComponent: 8, bytesPerRow: width * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!
        context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
        return (0..<height).map { visualRow in
            // 位图内存第 0 行就是视觉顶行（自上而下存储）。
            return (0..<width).map { x in
                let o = visualRow * width * 4 + x * 4
                return RGB(r: buffer[o], g: buffer[o + 1], b: buffer[o + 2])
            }
        }
    }

    private func assertPixels(
        _ image: CGImage, expected: [[RGB]],
        file: StaticString = #filePath, line: UInt = #line
    ) {
        let actual = colors(of: image)
        var mismatches: [String] = []
        guard actual.count == expected.count else {
            XCTFail("行数不匹配 期望 \(expected.count) 实际 \(actual.count)", file: file, line: line)
            return
        }
        for (r, row) in actual.enumerated() where row.count == expected[r].count {
            for (c, pixel) in row.enumerated() where !pixel.isClose(to: expected[r][c]) {
                mismatches.append("[\(r)][\(c)] 期望 \(expected[r][c]) 实际 \(pixel)")
            }
        }
        if !mismatches.isEmpty {
            XCTFail("像素不匹配：\n" + mismatches.joined(separator: "\n") + "\n实际 \(actual)", file: file, line: line)
        }
    }

    private func state(turns: Int = 0, flipH: Bool = false, flipV: Bool = false) -> ImageEditState {
        var state = ImageEditState()
        state.quarterTurns = turns
        state.flipHorizontal = flipH
        state.flipVertical = flipV
        return state
    }

    // MARK: - 旋转

    /// 一次顺时针：左上红 → 右上；画布 2×4。
    func testClockwiseQuarterTurn() throws {
        let image = try ImageEditRenderer.oriented(makeTestImage(), state: state(turns: 1))
        XCTAssertEqual(image.width, 2)
        XCTAssertEqual(image.height, 4)
        // 顶行 = 原左列自下而上（蓝、红），底行 = 原右列（黄、绿）。
        assertPixels(image, expected: [
            [.blue, .red],
            [.gray, .gray],
            [.gray, .gray],
            [.yellow, .green],
        ])
    }

    /// 两次 = 180°。
    func testHalfTurn() throws {
        let image = try ImageEditRenderer.oriented(makeTestImage(), state: state(turns: 2))
        XCTAssertEqual(image.width, 4)
        XCTAssertEqual(image.height, 2)
        assertPixels(image, expected: [
            [.yellow, .gray, .gray, .blue],
            [.green, .gray, .gray, .red],
        ])
    }

    /// 三次顺时针 = 逆时针：左上红 → 左下。
    func testThreeQuarterTurns() throws {
        let image = try ImageEditRenderer.oriented(makeTestImage(), state: state(turns: 3))
        XCTAssertEqual(image.width, 2)
        XCTAssertEqual(image.height, 4)
        // 顶行 = 原右列自上而下（绿、黄），底行 = 原左列（红、蓝）。
        assertPixels(image, expected: [
            [.green, .yellow],
            [.gray, .gray],
            [.gray, .gray],
            [.red, .blue],
        ])
    }

    /// 四次复位。
    func testFullTurnResets() throws {
        let image = try ImageEditRenderer.oriented(makeTestImage(), state: state(turns: 4))
        XCTAssertEqual(image.width, 4)
        XCTAssertEqual(image.height, 2)
        assertPixels(image, expected: [
            [.red, .gray, .gray, .green],
            [.blue, .gray, .gray, .yellow],
        ])
    }

    // MARK: - 翻转

    func testFlipHorizontal() throws {
        let image = try ImageEditRenderer.oriented(makeTestImage(), state: state(flipH: true))
        assertPixels(image, expected: [
            [.green, .gray, .gray, .red],
            [.yellow, .gray, .gray, .blue],
        ])
    }

    func testFlipVertical() throws {
        let image = try ImageEditRenderer.oriented(makeTestImage(), state: state(flipV: true))
        assertPixels(image, expected: [
            [.blue, .gray, .gray, .yellow],
            [.red, .gray, .gray, .green],
        ])
    }

    /// 关键语义：旋转 90° 后水平翻转，仍是屏幕空间的左右镜像
    /// （翻转轴不随旋转转动）。顺时针结果顶行 [蓝, 红] 镜像 → [红, 蓝]。
    func testFlipAfterRotationIsScreenSpaceMirror() throws {
        let image = try ImageEditRenderer.oriented(
            makeTestImage(), state: state(turns: 1, flipH: true)
        )
        XCTAssertEqual(image.width, 2)
        XCTAssertEqual(image.height, 4)
        assertPixels(image, expected: [
            [.red, .blue],
            [.gray, .gray],
            [.gray, .gray],
            [.green, .yellow],
        ])
    }

    // MARK: - 裁剪

    /// 裁上半（UI 归一化 0...0.5，原点左上）：保留视觉顶行（红/绿）。
    /// cgImage.cropping 像素矩形原点同为左上（已实验验证），直接映射。
    func testCropKeepsTopHalf() throws {
        let image = try ImageEditRenderer.cropped(
            makeTestImage(), cropRect: CGRect(x: 0, y: 0, width: 1, height: 0.5)
        )
        XCTAssertEqual(image.width, 4)
        XCTAssertEqual(image.height, 1)
        assertPixels(image, expected: [
            [.red, .gray, .gray, .green],
        ])
    }

    /// 裁下半（UI 归一化 0.5...1）：保留视觉底行（蓝/黄）。
    func testCropKeepsBottomHalf() throws {
        let image = try ImageEditRenderer.cropped(
            makeTestImage(), cropRect: CGRect(x: 0, y: 0.5, width: 1, height: 0.5)
        )
        XCTAssertEqual(image.width, 4)
        XCTAssertEqual(image.height, 1)
        assertPixels(image, expected: [
            [.blue, .gray, .gray, .yellow],
        ])
    }

    /// 空矩形原样返回。
    func testCropWithEmptyRectReturnsOriginal() throws {
        let base = try makeTestImage()
        let image = ImageEditRenderer.cropped(base, cropRect: .zero)
        XCTAssertEqual(image.width, base.width)
        XCTAssertEqual(image.height, base.height)
    }
}

private extension Optional where Wrapped: AnyObject {
    func unwrap() throws -> Wrapped {
        guard let value = self else { throw TestFailure() }
        return value
    }
}

private struct TestFailure: Error {}
