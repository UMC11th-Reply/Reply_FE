import CoreText
import SwiftUI

extension Color {
  package init(rgb: Int) {
    self.init(
      .sRGB, red: Double(rgb >> 16 & 255) / 255,
      green: Double(rgb >> 8 & 255) / 255, blue: Double(rgb & 255) / 255)
  }
  /// 라이트와 다크에서 다르게 보이는 색입니다. 키보드 배경은 시스템이 그립니다.
  private init(_ light: Int, dark: Int, darkAlpha: CGFloat = 1) {
    self.init(
      UIColor {
        $0.userInterfaceStyle == .dark
          ? UIColor(Color(rgb: dark)).withAlphaComponent(darkAlpha) : UIColor(Color(rgb: light))
      })
  }

  package static let ink = Color(0x2E2B2C, dark: 0xFFFFFF)
  package static let primaryInk = Color(rgb: 0x1A1A1A)
  package static let violet = Color(rgb: 0x4A2FE8)
  package static let lavender = Color(0xF5F3FF, dark: 0xFFFFFF, darkAlpha: 0.16)
  package static let hint = Color(0x9EA0A8, dark: 0xCCCED3)
  package static let secondaryInk = Color(0x75767B, dark: 0xCCCED3)
  package static let fog = Color(rgb: 0xEDEEF0)

  /// 변환 결과를 누르는 방법을 알려 주는 글자입니다.
  public static let guideInk = Color(0x737373, dark: 0xCCCED3)
  /// 카드와 버튼 위의 강조 글자입니다. 밝은 앱 위에서 `surface`가 밝아져도 읽히도록 다크에서는 `accent`보다 밝습니다.
  static let accentInk = Color(0x4A2FE8, dark: 0xD2CAFF)
  static let tagInk = Color(0x56565B, dark: 0xCCCED3)
  static let resultInk = Color(0x1A1A1A, dark: 0xFFFFFF)
  /// 흰 글자를 올리는 안내와 버튼의 면입니다. 다크에서는 밝은 앱 위의 카드와 겹쳐도 구분되는 밝기입니다.
  static let solid = Color(0x1A1A1A, dark: 0x757575)
  static let skeleton = Color(0xEDEEF0, dark: 0xFFFFFF, darkAlpha: 0.1)

  static let surface = Color(0xFFFFFF, dark: 0xFFFFFF, darkAlpha: 0.16)
  static let cursorKey = Color(0xF2F2F7, dark: 0xFFFFFF, darkAlpha: 0.1)
  static let popover = Color(0xFFFFFF, dark: 0x565656)
  static let dropdown = Color(0xFFFFFF, dark: 0x434343)
  static let accent = Color(0x4A2FE8, dark: 0xB4A8FF)
  static let emptyStar = Color(0xD2D3D9, dark: 0x8E9096)
  static let keyInk = Color(0x000000, dark: 0xFFFFFF)
  static let pressedKey = Color(0xE5E5E5, dark: 0x696969)
  static let pressedSpecialKey = Color(0xC5C5C9, dark: 0x828282)
  static let language = Color(0xCCCCCC, dark: 0xFFFFFF, darkAlpha: 0.3)
  static let selectedCategory = Color(0xBDBFCA, dark: 0xFFFFFF, darkAlpha: 0.135)
  static let barText = Color(0x161617, dark: 0xFFFFFF, darkAlpha: 0.85)
  static let barIcon = Color(0x2B2B2C, dark: 0xFFFFFF, darkAlpha: 0.72)
  static let pressedEmoji = Color(0xC0C0C4, dark: 0x797979)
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
    _ color: Color = .surface, radius: CGFloat = 10, shadow: Double = 0.15, blur: CGFloat = 3.5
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
  case categoryPeople, categoryNature, categoryFood, categoryActivity, categoryTravel

  static var bundle: Bundle { .module }
  public var image: Image { Image(rawValue, bundle: .module) }

  public func sized(_ size: CGFloat) -> some View {
    image.resizable().scaledToFit().frame(width: size, height: size).accessibilityHidden(true)
  }

  /// 한 가지 색으로 그린 아이콘에 현재 글자색을 입힙니다.
  func tinted(_ size: CGFloat) -> some View {
    image.renderingMode(.template).resizable().scaledToFit().frame(width: size, height: size)
      .accessibilityHidden(true)
  }
}

struct KeyPressStyle: ButtonStyle {
  func makeBody(configuration: Configuration) -> some View {
    configuration.label.opacity(configuration.isPressed ? 0.65 : 1)
  }
}
