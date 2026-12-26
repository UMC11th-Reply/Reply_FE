import CoreText
import SwiftUI

extension Color {
  package init(rgb: Int) {
    self.init(
      .sRGB, red: Double(rgb >> 16 & 255) / 255,
      green: Double(rgb >> 8 & 255) / 255, blue: Double(rgb & 255) / 255)
  }
  package static let ink = Color(rgb: 0x2E2B2C)
  package static let primaryInk = Color(rgb: 0x1A1A1A)
  package static let violet = Color(rgb: 0x4A2FE8)
  package static let lavender = Color(rgb: 0xF5F3FF)
  package static let hint = Color(rgb: 0x9EA0A8)
  package static let secondaryInk = Color(rgb: 0x75767B)
  package static let fog = Color(rgb: 0xEDEEF0)
}

enum KeyboardType {
  private static let face: CGFont? = {
    guard let url = Bundle.module.url(forResource: "PretendardVariable", withExtension: "ttf"),
      let data = CGDataProvider(url: url as CFURL)
    else { return nil }
    return CGFont(data)
  }()

  static func font(_ size: CGFloat, _ weight: Int) -> UIFont {
    guard let face else { return .systemFont(ofSize: size) }
    let base = CTFontCreateWithGraphicsFont(face, size, nil, nil)
    let axis = 0x7767_6874  // wght
    let descriptor = CTFontDescriptorCreateWithAttributes(
      [kCTFontVariationAttribute: [axis: weight]] as CFDictionary)
    return CTFontCreateCopyWithAttributes(base, size, nil, descriptor) as UIFont
  }
}

extension View {
  package func labelStyle(_ size: CGFloat = 14, _ weight: Int = 500, _ color: Color = .ink)
    -> some View
  {
    let font = KeyboardType.font(size, weight)
    let gap = max(0, (size * 1.5).rounded() - font.lineHeight)
    return self.font(Font(font)).lineSpacing(gap).padding(.vertical, gap / 2).foregroundColor(color)
  }

  func panel(
    _ color: Color = .white, radius: CGFloat = 10, shadow: Double = 0.15, blur: CGFloat = 3.5
  ) -> some View {
    background(
      RoundedRectangle(cornerRadius: radius).fill(color)
        .shadow(color: .black.opacity(shadow), radius: blur, y: 1)
    )
    .contentShape(Rectangle())
  }
}

public enum KeyboardIcon: String, CaseIterable {
  case polish, phrases, generate, refresh, add, paste, rating, logo, back
  case starOn, starOff, shift, delete, number, emoji, enter, globe, mic

  static var bundle: Bundle { .module }
  public var image: Image { Image(rawValue, bundle: .module) }

  public func sized(_ size: CGFloat) -> some View {
    image.resizable().scaledToFit().frame(width: size, height: size).accessibilityHidden(true)
  }
}

struct KeyPressStyle: ButtonStyle {
  func makeBody(configuration: Configuration) -> some View {
    configuration.label.opacity(configuration.isPressed ? 0.65 : 1)
  }
}
