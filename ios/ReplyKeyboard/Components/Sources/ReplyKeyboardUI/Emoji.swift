import CoreText
import SwiftUI

/// 이모지 패널의 카테고리입니다. 순서는 iOS 기본 이모지 자판과 같습니다.
public enum EmojiCategory: Int, CaseIterable {
  case people, nature, food, activity, travel, objects, symbols, flags

  var name: String {
    switch self {
    case .people: return "스마일리 및 사람"
    case .nature: return "동물 및 자연"
    case .food: return "음식 및 음료"
    case .activity: return "활동"
    case .travel: return "여행 및 장소"
    case .objects: return "사물"
    case .symbols: return "기호"
    case .flags: return "깃발"
    }
  }

  /// 모양과 크기를 iOS 기본 이모지 자판에 맞춥니다. SF Symbols에 비슷한 모양이 없는 것은 직접 그렸습니다.
  @ViewBuilder var icon: some View {
    if let symbol {
      Image(systemName: symbol).font(.system(size: self == .symbols ? 16 : 17))
    } else if let drawing {
      drawing.tinted(24)
    }
  }

  /// iOS 15.0부터 있는 SF Symbols 이름입니다.
  var symbol: String? {
    switch self {
    case .objects: return "lightbulb"
    case .symbols: return "heart"
    case .flags: return "flag"
    default: return nil
    }
  }

  var drawing: KeyboardIcon? {
    switch self {
    case .people: return .categoryPeople
    case .nature: return .categoryNature
    case .food: return .categoryFood
    case .activity: return .categoryActivity
    case .travel: return .categoryTravel
    default: return nil
    }
  }
}

enum EmojiList {
  /// 이 기기에서 그릴 수 있는 이모지를 `EmojiCategory` 순서로 담습니다. 패널을 처음 열 때 한 번만 읽습니다.
  static let sections: [[Character]] = {
    guard let url = Bundle.module.url(forResource: "emoji", withExtension: "txt"),
      let text = try? String(contentsOf: url, encoding: .utf8)
    else { return [] }
    return parse(text, isSupported: isSupported)
  }()

  /// 한 줄이 한 카테고리입니다. `+`가 붙은 이모지는 기기에 따라 없을 수 있어 지원하는지 확인합니다.
  static func parse(_ text: String, isSupported: (Character) -> Bool) -> [[Character]] {
    text.split(separator: "\n").map { line in
      line.split(separator: " ").compactMap { item in
        let needsCheck = item.first == "+"
        let emoji = needsCheck ? item.dropFirst() : item
        guard emoji.count == 1, let character = emoji.first else { return nil }
        return needsCheck && !isSupported(character) ? nil : character
      }
    }
  }

  private static let font = CTFontCreateWithName("AppleColorEmoji" as CFString, 16, nil)
  private static let width = measure("😀")

  /// 지원하지 않는 이모지는 다른 글꼴의 네모로 그려지거나 여러 개로 나뉘어 넓어집니다.
  static func isSupported(_ emoji: Character) -> Bool {
    width != nil && measure(emoji) == width
  }

  private static func measure(_ emoji: Character) -> Double? {
    let text = NSAttributedString(
      string: String(emoji), attributes: [kCTFontAttributeName as NSAttributedString.Key: font])
    let line = CTLineCreateWithAttributedString(text)
    for case let run as CTRun in CTLineGetGlyphRuns(line) as [AnyObject] {
      let attributes = CTRunGetAttributes(run) as NSDictionary
      guard let font = attributes[kCTFontAttributeName] as? UIFont,
        font.fontName.contains("AppleColorEmoji")
      else { return nil }
    }
    return CTLineGetTypographicBounds(line, nil, nil, nil)
  }
}
