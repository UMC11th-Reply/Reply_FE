import SwiftUI
import XCTest

@testable import ReplyKeyboardUI

/// 다크 모드의 글자와 면이 배경에 묻히지 않고, 라이트 모드의 색은 시안 그대로인지 확인합니다.
final class DarkModeTests: XCTestCase {
  private typealias RGB = [CGFloat]

  /// 키보드 배경은 시스템이 그립니다. 뒤쪽 앱이 어두울 때와 밝을 때 시뮬레이터에서 잰 값입니다.
  private let backdrops = [0x202020, 0x373737]

  func testLightColorsStayTheSame() {
    let colors: [(Color, Int)] = [
      (.accent, 0x4A2FE8), (.accentInk, 0x4A2FE8), (.tagInk, 0x56565B), (.resultInk, 0x1A1A1A),
      (.guideInk, 0x737373), (.solid, 0x1A1A1A), (.skeleton, 0xEDEEF0), (.lavender, 0xF5F3FF),
      (.surface, 0xFFFFFF),
    ]
    for (color, value) in colors {
      let light = resolve(color, .light, over: rgb(0x000000))
      for (channel, expected) in zip(light, rgb(value)) {
        XCTAssertEqual(channel, expected, accuracy: 0.001, String(value, radix: 16))
      }
    }
  }

  func testDarkContrast() {
    for backdrop in backdrops.map(rgb) {
      let card = resolve(.surface, .dark, over: backdrop)
      let pressed = resolve(.lavender, .dark, over: card)
      let texts: [(String, Color, RGB)] = [
        ("진행 문구", .accent, backdrop), ("변환 완료", .accentInk, backdrop),
        ("변환 안내", .guideInk, backdrop), ("변환 중", .accentInk, resolve(.lavender, .dark, over: backdrop)),
        ("공지 포함", .accentInk, card), ("이유 태그", .tagInk, card), ("변환 결과", .resultInk, card),
        ("누른 변환 결과", .resultInk, pressed),
        ("안내와 버튼", .white, resolve(.solid, .dark, over: backdrop)),
      ]
      for (name, text, back) in texts {
        XCTAssertGreaterThan(contrast(resolve(text, .dark, over: back), back), 4.5, name)
      }

      let track = resolve(Color.surface.opacity(0.55), .dark, over: backdrop)
      XCTAssertGreaterThan(contrast(resolve(.hint, .dark, over: track), track), 3)
      // 안내와 버튼의 면은 배경뿐 아니라 겹치는 자판과도 구분되어야 합니다.
      let solid = resolve(.solid, .dark, over: backdrop)
      XCTAssertGreaterThan(contrast(solid, backdrop), 2.5)
      XCTAssertGreaterThan(contrast(solid, card), 1.5)
      // 자리 표시 막대는 라이트처럼 옅게 보입니다.
      let skeleton = contrast(resolve(.skeleton, .dark, over: card), card)
      XCTAssertGreaterThan(skeleton, 1.1)
      XCTAssertLessThan(skeleton, 1.5)
    }
  }

  /// 색 이름이 아니라 실제로 그린 화면에서 글자를 바로 뒤의 면과 비교합니다.
  /// 아이콘이나 바깥 배경이 섞이지 않도록 `text`만큼 안쪽을 잘라 글자 영역만 봅니다.
  @MainActor
  func testDarkTextIsReadable() throws {
    guard #available(iOS 16, *) else {
      throw XCTSkip("이미지 렌더링 테스트는 iOS 16 이상에서 실행합니다.")
    }
    let views: [(name: String, view: AnyView, text: EdgeInsets)] = [
      ("진행 문구", AnyView(GeneratingIndicator()), inset(6, leading: 24)),
      ("이유 태그", AnyView(ContextTag("위생")), inset(4, leading: 10, trailing: 10)),
      ("공지 포함", AnyView(StrategyCard("", showsNotice: true) {}), inset(12, leading: 14, trailing: 14)),
      ("변환 중", AnyView(ConversionStatus(.loading)), inset(9, leading: 22)),
      ("변환 완료", AnyView(ConversionStatus(.complete)), inset(9, leading: 22)),
      ("변환 결과", AnyView(ConvertResultCard("변환 결과") {}), inset(16, leading: 16, trailing: 16)),
      ("안내", AnyView(NoticeToast("안내")), inset(8, leading: 18, trailing: 18)),
      // 안내는 툴바의 흰 아이콘과 문구 카드의 흰 글자 위에도 겹칩니다.
      (
        "흰 아이콘 위 안내", AnyView(NoticeToast("안내").background(Color.white)),
        inset(8, leading: 18, trailing: 18)
      ),
    ]
    for backdrop in backdrops {
      for (name, view, text) in views {
        let pixels = try render(view.background(Color(rgb: backdrop)), text: text)
        let counts = Dictionary(grouping: pixels, by: { $0 }).mapValues(\.count)
        let back = rgb(try XCTUnwrap(counts.max { $0.value < $1.value }?.key))
        // 획 가운데처럼 가장자리 보간이 없는 픽셀이 글자색입니다. 튀는 픽셀 몇 개로는 통과하지 않습니다.
        let readable = counts.filter { contrast(rgb($0.key), back) > 4.5 }.values.reduce(0, +)
        XCTAssertGreaterThan(readable, 50, "\(name) \(String(backdrop, radix: 16))")
      }
    }
  }

  private func inset(_ vertical: CGFloat, leading: CGFloat, trailing: CGFloat = 0) -> EdgeInsets {
    EdgeInsets(top: vertical, leading: leading, bottom: vertical, trailing: trailing)
  }

  /// 내용 크기에 맞춰 그린 뒤 `text`만큼 안쪽만 돌려줍니다.
  @available(iOS 16, *)
  @MainActor
  private func render(_ view: some View, text: EdgeInsets) throws -> [Int] {
    let scale: CGFloat = 3
    var image: CGImage?
    UITraitCollection(userInterfaceStyle: .dark).performAsCurrent {
      let renderer = ImageRenderer(
        content: view.fixedSize().environment(\.colorScheme, .dark))
      renderer.scale = scale
      image = renderer.cgImage
    }
    let full = try XCTUnwrap(image)
    let area = CGRect(
      x: text.leading * scale, y: text.top * scale,
      width: CGFloat(full.width) - (text.leading + text.trailing) * scale,
      height: CGFloat(full.height) - (text.top + text.bottom) * scale)
    let source = try XCTUnwrap(full.cropping(to: area))
    var bytes = [UInt8](repeating: 0, count: source.width * source.height * 4)
    let context = try XCTUnwrap(
      CGContext(
        data: &bytes, width: source.width, height: source.height, bitsPerComponent: 8,
        bytesPerRow: source.width * 4,
        space: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
    context.draw(source, in: CGRect(x: 0, y: 0, width: source.width, height: source.height))
    return stride(from: 0, to: bytes.count, by: 4).map { index in
      Int(bytes[index]) << 16 | Int(bytes[index + 1]) << 8 | Int(bytes[index + 2])
    }
  }

  private func rgb(_ value: Int) -> RGB {
    [value >> 16 & 255, value >> 8 & 255, value & 255].map { CGFloat($0) / 255 }
  }

  private func resolve(_ color: Color, _ style: UIUserInterfaceStyle, over back: RGB) -> RGB {
    var (red, green, blue, alpha): (CGFloat, CGFloat, CGFloat, CGFloat) = (0, 0, 0, 0)
    UIColor(color).resolvedColor(with: UITraitCollection(userInterfaceStyle: style))
      .getRed(&red, green: &green, blue: &blue, alpha: &alpha)
    return zip([red, green, blue], back).map { $0 * alpha + $1 * (1 - alpha) }
  }

  private func contrast(_ first: RGB, _ second: RGB) -> CGFloat {
    func luminance(_ color: RGB) -> CGFloat {
      let linear = color.map { $0 <= 0.03928 ? $0 / 12.92 : pow(($0 + 0.055) / 1.055, 2.4) }
      return 0.2126 * linear[0] + 0.7152 * linear[1] + 0.0722 * linear[2]
    }
    let (high, low) = (max(luminance(first), luminance(second)), min(luminance(first), luminance(second)))
    return (high + 0.05) / (low + 0.05)
  }
}
