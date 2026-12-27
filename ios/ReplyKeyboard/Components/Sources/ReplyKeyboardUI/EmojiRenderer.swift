import CoreText
import UIKit

/// 이모지를 이미지로 그립니다.
///
/// iOS는 한 번 그린 이모지의 비트맵을 글꼴 객체가 살아 있는 동안 계속 보관합니다. `UILabel`로 목록 전체를 넘기면
/// 약 90MB가 쌓여 키보드가 종료될 수 있어, 글꼴을 따로 열어 쓰고 일정 개수마다 새로 만들어 비웁니다.
final class EmojiRenderer {
  static let size = CGSize(width: 48, height: 48)
  private static let fontSize: CGFloat = 38
  private static let drawsPerFont = 100

  private let source: CGDataProvider?
  private let open: (CGDataProvider?) -> CTFont?
  private var font: CTFont
  private var drawn = 0
  /// 글꼴을 따로 열지 못하면 비트맵이 계속 쌓이므로 해상도를 낮춥니다. 글꼴에는 크기별 그림이 들어 있어,
  /// 64픽셀을 넘으면 더 큰 그림을 쓰면서 쌓이는 양이 세 배로 늘어납니다.
  private static let sharedFontScale = 64 / fontSize
  private let sharesFont: Bool

  init(
    url: URL? = EmojiRenderer.fontURL,
    open: @escaping (CGDataProvider?) -> CTFont? = EmojiRenderer.open
  ) {
    self.open = open
    source = url.flatMap { CGDataProvider(url: $0 as CFURL) }
    let own = open(source)
    font = own ?? CTFontCreateWithName("AppleColorEmoji" as CFString, Self.fontSize, nil)
    sharesFont = own == nil
  }

  static var fontURL: URL? {
    let font = CTFontCreateWithName("AppleColorEmoji" as CFString, fontSize, nil)
    return CTFontCopyAttribute(font, kCTFontURLAttribute) as? URL
  }

  static func open(_ source: CGDataProvider?) -> CTFont? {
    guard let source, let font = CGFont(source),
      (font.postScriptName as String?)?.contains("AppleColorEmoji") == true
    else { return nil }
    return CTFontCreateWithGraphicsFont(font, fontSize, nil, nil)
  }

  func image(for emoji: Character, scale: CGFloat) -> UIImage {
    if !sharesFont, drawn >= Self.drawsPerFont {
      // 다시 열지 못하면 쓰던 글꼴로 그리고, 같은 개수를 그린 뒤 다시 시도합니다.
      font = open(source) ?? font
      drawn = 0
    }
    drawn += 1

    let format = UIGraphicsImageRendererFormat()
    if scale > 0 { format.scale = scale }
    if sharesFont { format.scale = min(format.scale, Self.sharedFontScale) }
    format.preferredRange = .standard
    let line = CTLineCreateWithAttributedString(
      NSAttributedString(
        string: String(emoji), attributes: [kCTFontAttributeName as NSAttributedString.Key: font]))
    var (ascent, descent): (CGFloat, CGFloat) = (0, 0)
    let width = CTLineGetTypographicBounds(line, &ascent, &descent, nil)
    return UIGraphicsImageRenderer(size: Self.size, format: format).image { renderer in
      let context = renderer.cgContext
      context.translateBy(x: 0, y: Self.size.height)
      context.scaleBy(x: 1, y: -1)
      context.textPosition = CGPoint(
        x: (Self.size.width - width) / 2, y: (Self.size.height - ascent - descent) / 2 + descent)
      CTLineDraw(line, context)
    }
  }
}
