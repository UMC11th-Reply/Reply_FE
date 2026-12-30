import SwiftUI

/// 자판은 키 이벤트만 전달합니다. 조합·삽입·키보드 전환은 확장 컨트롤러에서 처리합니다.
public enum KeyboardKey: Hashable {
  case character(Character)
  case shift, delete, korean, number, symbol, emoji, space, enter, nextKeyboard
  /// 이모지 패널 안에서 카테고리를 옮깁니다. `KeyboardKeysView`가 처리해 `onKey`로는 전달하지 않습니다.
  case category(EmojiCategory)

  var name: String {
    switch self {
    case .character(let character): return String(character)
    case .shift: return "쌍자음"
    case .delete: return "지우기"
    case .korean: return "한글"
    case .number: return "숫자"
    case .symbol: return "기호"
    case .emoji: return "이모지"
    case .space: return "스페이스"
    case .enter: return "줄 바꿈"
    case .nextKeyboard: return "다음 키보드"
    case .category(let category): return category.name
    }
  }

  var isSpecial: Bool {
    switch self {
    case .character, .space: return false
    default: return true
    }
  }

  /// 손가락을 뗄 때까지 기다리지 않고 닿자마자 동작하는 키입니다.
  var actsOnTouchDown: Bool {
    switch self {
    case .shift, .delete, .korean, .number, .symbol, .category: return true
    default: return false
    }
  }
}

public enum KeyboardPage {
  case korean, number, symbol, emoji
}

/// 키의 위치와 크기입니다. 그리기와 터치 판정이 같은 값을 씁니다.
///
/// 크기는 iOS 27 기본 한국어 자판에서 잰 값입니다. 폭은 화면 폭에서 계산하고, 끝을 따로 반올림해 오차가 쌓이지 않습니다.
struct KeyLayout {
  struct Item: Identifiable {
    let id: KeyboardKey
    let frame: CGRect
    /// 글자와 아이콘을 놓는 높이입니다. 낮춘 키에서도 키 위 끝에서 기본 자판과 같은 거리에 오도록 원래 높이를 씁니다.
    var labelHeight: CGFloat?
  }

  /// 자판이 놓일 화면입니다.
  struct Screen: Equatable {
    var width: CGFloat = 0
    /// 가로 방향입니다.
    var compact = false
    /// 홈 버튼이 있는 기종처럼 지구본을 자판 안에 둡니다.
    var globe = false
    var scale: CGFloat = 3

    private var isLarge: Bool { !compact && width >= 414 }

    var keyHeight: CGFloat { compact ? 32 : isLarge ? 45 : width > 375 ? 43 : 42 }
    var rowPitch: CGFloat { (compact ? 40 : isLarge ? 56 : 54) - (overflow - cut) / 3 }
    /// 첫 줄 위의 여백입니다. 세로 방향은 툴바의 아래 여백 1pt를 더해 Figma처럼 툴바 버튼과 17pt 떨어집니다.
    var top: CGFloat { compact ? 18 : 16 }
    var bottom: CGFloat { globe ? 4 : compact ? 2 : isLarge ? 7 : 0 }
    /// 기본 자판의 맨 아랫줄은 시스템이 확장에 내주는 화면보다 4pt 아래까지 내려가는 기종이 있습니다. 확장은 그 밖에
    /// 그릴 수 없습니다. 첫 줄은 기본 자판과 같은 자리에 두고, 모자란 4pt의 절반은 줄 사이에서, 절반은 아랫줄 키에서 줄입니다.
    private var overflow: CGFloat { globe || compact || isLarge ? 0 : 4 }
    var cut: CGFloat { overflow / 2 }
    var height: CGFloat { top + rowPitch * 3 + keyHeight - cut + bottom }

    /// 화면 끝과 첫 키 사이의 여백입니다.
    var side: CGFloat {
      guard compact else { return 6.5 }
      return globe ? max(4, (width - 523) / 2) : 4
    }
  }

  private static let gap: CGFloat = 6

  let screen: Screen
  let rows: [[Item]]
  private let pitch: CGFloat
  /// 첫 줄이 받는 터치 영역의 위쪽 끝입니다. 이모지 패널에서는 이 위에 이모지 목록이 놓입니다.
  let touchTop: CGFloat
  /// 이보다 위쪽에는 키가 없습니다.
  private let minY: CGFloat
  /// 키에서 이보다 멀면 누르지 않은 것으로 봅니다. 가로 방향 이모지 패널은 아랫줄의 양옆이 비어 있습니다.
  private let reach: CGFloat

  static func characters(_ page: KeyboardPage, shifted: Bool) -> [String] {
    switch page {
    case .korean:
      return [shifted ? "ㅃㅉㄸㄲㅆㅛㅕㅑㅒㅖ" : "ㅂㅈㄷㄱㅅㅛㅕㅑㅐㅔ", "ㅁㄴㅇㄹㅎㅗㅓㅏㅣ", "ㅋㅌㅊㅍㅠㅜㅡ"]
    case .number: return ["1234567890", "-/:;()₩&@\"", ".,?!'"]
    case .symbol: return ["[]{}#%^*+=", "_\\|~<>$£¥•", ".,?!'"]
    case .emoji: return []
    }
  }

  init(page: KeyboardPage, shifted: Bool, screen: Screen) {
    self.screen = screen
    if page == .emoji {
      let bar = Self.emojiBar(screen)
      touchTop = bar[0].frame.minY
      pitch = bar[0].frame.height
      minY = touchTop
      reach = 24
      rows = [bar]
      return
    }

    // 모든 키는 첫 줄 열 개의 간격을 기준으로 놓입니다.
    let column = max(0, screen.width - screen.side * 2 + Self.gap) / 10
    func round(_ value: CGFloat) -> CGFloat { (value * screen.scale).rounded() / screen.scale }
    /// `start`번째 칸에서 `end`번째 칸 앞까지를 채우는 키입니다.
    func item(_ key: KeyboardKey, _ row: Int, from start: CGFloat, to end: CGFloat) -> Item {
      let left = round(screen.side + column * start)
      let right = max(left, round(screen.side + column * end - Self.gap))
      let y = round(screen.top + screen.rowPitch * CGFloat(row))
      return Item(
        id: key,
        frame: CGRect(
          x: left, y: y, width: right - left, height: screen.keyHeight - (row == 3 ? screen.cut : 0)
        ),
        // 스페이스의 언어 표시는 키 아래 끝에서 잰 거리를 기본 자판과 맞춥니다.
        labelHeight: key == .space ? nil : screen.keyHeight)
    }
    func row(_ index: Int, from start: CGFloat, to end: CGFloat, _ keys: [KeyboardKey]) -> [Item] {
      let step = (end - start) / CGFloat(keys.count)
      return keys.enumerated().map {
        item($1, index, from: start + step * CGFloat($0), to: start + step * CGFloat($0 + 1))
      }
    }

    let letters = Self.characters(page, shifted: shifted).map { $0.map(KeyboardKey.character) }
    let indent = (10 - CGFloat(letters[1].count)) / 2
    let side: KeyboardKey = page == .korean ? .shift : page == .number ? .symbol : .number
    // Shift와 삭제는 글자 키와의 틈이 화면이 넓을수록 조금씩 벌어집니다.
    let sideEnd = column == 0 ? 0 : 1.5 - (0.215 * column + 5.15 - Self.gap) / column

    var bottom: [(KeyboardKey, CGFloat)] = [(page == .korean ? .number : .korean, 1.25)]
    if screen.globe { bottom.append((.nextKeyboard, 1.25)) }
    bottom.append((.emoji, screen.globe ? 1 : 1.25))
    if screen.compact { bottom = bottom.map { ($0.0, $0.0 == .emoji && screen.globe ? 0.8 : 1) } }
    let enter: CGFloat = screen.compact ? 2 : 2.5
    bottom.append((.space, 10 - enter - bottom.reduce(0) { $0 + $1.1 }))
    bottom.append((.enter, enter))
    var start: CGFloat = 0
    let last: [Item] = bottom.map { key, width in
      defer { start += width }
      return item(key, 3, from: start, to: start + width)
    }

    rows = [
      row(0, from: 0, to: 10, letters[0]),
      row(1, from: indent, to: 10 - indent, letters[1]),
      [item(side, 2, from: 0, to: sideEnd)] + row(2, from: 1.5, to: 8.5, letters[2])
        + [item(.delete, 2, from: 10 - sideEnd, to: 10)],
      last,
    ]
    pitch = screen.rowPitch
    touchTop = screen.top - (screen.rowPitch - screen.keyHeight) / 2
    minY = screen.top / 2
    reach = .infinity
  }

  /// 이모지 패널의 아랫줄입니다. iOS 기본 이모지 자판에서 잰 자리에 맞춥니다.
  ///
  /// 카테고리는 개수와 관계없이 화면 폭에 비례하는 구간에 고르게 놓이고, 양 끝의 버튼은 끝에서 일정한 거리에 있습니다.
  private static func emojiBar(_ screen: Screen) -> [Item] {
    let (compact, globe) = (screen.compact, screen.globe)
    // 가로 방향에서는 가운데로 모이고, 홈 버튼이 있는 기종은 여백이 더 넓습니다.
    let inset: CGFloat = compact ? (globe ? 81 : 57) : 0
    let full = max(0, screen.width - inset * 2)
    let height: CGFloat = compact ? 34 : 36
    let midY = screen.height - (compact ? (globe ? 26 : 21) : 20)
    func item(_ key: KeyboardKey, x: CGFloat, width: CGFloat) -> Item {
      Item(
        id: key,
        frame: CGRect(x: inset + x - width / 2, y: midY - height / 2, width: width, height: height))
    }

    // 지구본은 기본 자판에서 최근 사용이 놓이는 맨 앞 칸에 둡니다.
    let middle = (globe ? [.nextKeyboard] : []) + EmojiCategory.allCases.map(KeyboardKey.category)
    let start = full * (compact ? 0.154 : 0.168)
    let step = full * (compact ? 0.575 : 0.664) / CGFloat(middle.count - 1)
    let korean = max(0, min(34, (start - step / 2 - 27) * 2))
    return [item(.korean, x: 27, width: korean)]
      + middle.enumerated().map { item($1, x: start + step * CGFloat($0), width: min(step, 44)) }
      + [item(.delete, x: full - 24.3, width: 28)]
  }

  /// 누른 글자를 크게 보여 주는 팝업의 자리입니다. 키 바로 위에 뜨고, 양 끝의 키에서는 화면 끝에 붙습니다.
  /// 확장은 키보드 밖에 그릴 수 없어, 첫 줄에서는 가장 낮은 툴바(메인 42pt)의 위 끝을 넘지 않게 높이를 줄입니다.
  func popup(for key: CGRect) -> CGRect {
    let wide = key.width > (rows.first?.first?.frame.width ?? 0) + 1
    let height: CGFloat =
      screen.compact ? (wide ? 64.5 : 57) : wide ? 65.5 : screen.keyHeight + 17.33
    let width = key.width + 24
    let bottom = key.minY - 3.33
    let top = max(-42, bottom - height)
    return CGRect(
      x: min(max(0, key.midX - width / 2), screen.width - width), y: top,
      width: width, height: bottom - top)
  }

  /// 키 사이를 눌러도 가장 가까운 키를 돌려줍니다. 자판보다 위쪽이면 없습니다. `held`는 그 손가락이 누르고 있던 키입니다.
  func key(at point: CGPoint, held: KeyboardKey? = nil) -> KeyboardKey? {
    guard point.y >= minY else { return nil }
    guard let key = nearest(in: row(at: point, held: held), to: point.x),
      distance(key.frame, point.x) <= reach
    else { return nil }
    return key.id
  }

  private func row(at point: CGPoint, held: KeyboardKey?) -> Int {
    let index = min(max(0, Int((point.y - touchTop) / pitch)), rows.count - 1)
    guard index >= 2, screen.cut > 0, let bottom = nearest(in: 3, to: point.x) else { return index }
    // 누른 채 조금 밀려도 줄을 바꾸지 않습니다. 기본 자판도 셋째 줄 키는 아랫줄 키에 닿을 때까지, 아랫줄 키는 셋째 줄
    // 키 안쪽 약 10pt까지 처음 누른 키를 지킵니다.
    if rows[2].contains(where: { $0.id == held }), point.y < bottom.frame.minY { return 2 }
    if rows[3].contains(where: { $0.id == held }), point.y > rows[2][0].frame.maxY - 10 { return 3 }
    return point.y >= touchTop(ofBottom: bottom) ? 3 : 2
  }

  /// 셋째 줄과 아랫줄 사이의 틈을 나누는 자리입니다. 기본 자판은 스페이스가 틈을 거의 다 받고, 123과 이모지 위의 틈은
  /// Shift와 글자가 받습니다. 낮춘 아랫줄에서 스페이스를 놓치지 않으면서 셋째 줄 키를 지키도록 같은 비율로 나눕니다.
  private func touchTop(ofBottom key: Item) -> CGFloat {
    switch key.id {
    case .space: return rows[2][0].frame.maxY + 1
    case .enter: return key.frame.minY - 3
    default: return key.frame.minY
    }
  }

  private func nearest(in row: Int, to x: CGFloat) -> Item? {
    rows[row].min { distance($0.frame, x) < distance($1.frame, x) }
  }

  private func distance(_ frame: CGRect, _ x: CGFloat) -> CGFloat {
    max(frame.minX - x, x - frame.maxX, 0)
  }
}

/// 키에 그리는 글자입니다. iOS 기본 자판과 모양과 자리가 가장 비슷한 공개 글꼴을 글자마다 고릅니다.
struct KeyGlyph {
  enum Face {
    /// `raised`는 괄호와 하이픈을 숫자 높이에 맞춥니다. `thin`은 확대한 한글의 획을 가늘게 합니다.
    case system, raised, monospaced, gothic, thin

    func font(_ size: CGFloat, _ weight: UIFont.Weight = .regular) -> UIFont {
      let base = UIFont.systemFont(ofSize: size, weight: weight)
      switch self {
      case .system: return base
      case .monospaced: return .monospacedSystemFont(ofSize: size, weight: weight)
      case .gothic: return UIFont(name: "AppleSDGothicNeo-Medium", size: size) ?? base
      case .thin: return UIFont(name: "AppleSDGothicNeo-UltraLight", size: size) ?? base
      case .raised:
        let feature: [UIFontDescriptor.FeatureKey: Int] = [
          .type: kCaseSensitiveLayoutType, .selector: kCaseSensitiveLayoutOnSelector,
        ]
        let descriptor = base.fontDescriptor.addingAttributes([.featureSettings: [feature]])
        return UIFont(descriptor: descriptor, size: size)
      }
    }
  }

  let text: String
  let font: UIFont
  let offset: CGSize

  var view: some View { Text(text).font(Font(font)).fixedSize().offset(offset) }

  /// 기본 자판은 가로 방향에서 글자를 조금 작게 그립니다.
  enum Use { case key, compactKey, popup }

  private struct Style: Hashable {
    let character: Character
    let use: Use
  }
  private static var cache: [Style: KeyGlyph] = [:]

  static func of(_ character: Character, _ use: Use) -> KeyGlyph {
    let style = Style(character: character, use: use)
    if let glyph = cache[style] { return glyph }
    let glyph = character.isLetter ? hangul(character, use) : symbol(character, use)
    cache[style] = glyph
    return glyph
  }

  private static func hangul(_ character: Character, _ use: Use) -> KeyGlyph {
    // 글꼴의 줄 높이 가운데에 그리면 치우쳐 보이는 글자를 옮깁니다. 앞은 키, 뒤는 확대 팝업의 값입니다.
    let y: (key: CGFloat, popup: CGFloat) =
      switch character {
      case "ㅠ", "ㅜ": (-4, -7.5)
      case "ㅡ": (-4, -9.3)
      case "ㅕ", "ㅑ", "ㅐ", "ㅔ", "ㅒ", "ㅖ", "ㅓ", "ㅏ", "ㅣ": (-1, -2)
      default: (0, -1)
      }
    if use == .popup {
      return KeyGlyph(
        text: String(character), font: Face.thin.font(37), offset: CGSize(width: 0, height: y.popup)
      )
    }
    // 획의 무게중심이 기본 자판과 1픽셀 넘게 어긋나는 글자를 맞춥니다. 가로 방향은 글자가 작아 어긋남이 다릅니다.
    let x: CGFloat =
      switch character {
      case "ㅏ": -1
      case _ where use == .compactKey: 0
      case "ㅓ", "ㅎ", "ㅍ": -0.67
      case "ㄴ", "ㅌ", "ㄲ", "ㅋ", "ㅜ": -0.33
      case "ㅛ", "ㅊ": 0.33
      case "ㅗ", "ㅠ": 0.5
      case "ㄸ": 0.67
      default: 0
      }
    let nudge: CGFloat =
      switch character {
      case _ where use == .compactKey: 0
      case "ㅈ", "ㅉ": 0.67
      case "ㅅ", "ㅆ", "ㅗ", "ㅋ": 0.33
      case "ㅡ": -0.33
      default: 0
      }
    let scale: CGFloat = use == .key ? 1 : 0.91
    return KeyGlyph(
      text: String(character), font: Face.system.font(22.5 * scale),
      offset: CGSize(
        width: x, height: (use == .key ? y.key : y.key * scale + 0.8) + nudge))
  }

  private static func symbol(_ character: Character, _ use: Use) -> KeyGlyph {
    let enlarged = use == .popup
    // 숫자와 같은 줄에서 얼마나 내려 그리는지도 함께 정합니다.
    let (face, size, drop): (Face, CGFloat, CGFloat) =
      switch character {
      case "0"..."9": (.system, 21.5, 0)
      case ".", ",": (.system, 22, 2.7)
      case ":": (.system, 24, enlarged ? -2 : 0.4)
      case "_": (.system, 22, enlarged ? 0 : 3)
      case "•": (.system, 37, 2.7)
      case "#" where !enlarged: (.system, 24, 0)
      case "/", "\\", "|": (.gothic, 21.5, 0)
      case "₩", "£", "¥": (.monospaced, 21.5, 0)
      case "~": (.monospaced, 22, 0)
      case "<", ">": (.monospaced, 22.5, -1)
      case "^", "=": (.monospaced, 20, -1.7)
      case "*": (.raised, 20, -0.7)
      case "-", "+", "%": (.raised, 22, enlarged ? 0 : -0.6)
      default: (.raised, 22, 0)
      }
    let scale: CGFloat = enlarged ? 37 / 22 : use == .key ? 1 : 0.91
    // 숫자와 기호는 기본 자판의 획이 조금 더 굵습니다.
    let weight: UIFont.Weight =
      switch character {
      case _ where enlarged: .regular
      case ".", ",": .medium
      case "0"..."9", "[", "]", "{", "}", "(", ")", "!", "₩", ":": .init(0.1)
      default: .regular
      }
    let font = face.font(size * scale, weight)
    // 글꼴과 크기가 달라도 숫자와 같은 줄에 놓습니다.
    let baseline =
      (enlarged ? 11.4 : use == .key ? 6.7 : 6.8) - (font.ascender - font.lineHeight / 2)
    let text = character == "\"" ? "”" : character == "'" ? "’" : String(character)
    let nudge: CGSize =
      switch character {
      case _ where enlarged: .zero
      case "?": CGSize(width: -0.33, height: -0.33)
      case "!": CGSize(width: 0, height: -0.33)
      case ";", "@", "~", "¥", "+", "4", "9", ".", ",", "}": CGSize(width: -0.33, height: 0)
      case "#", ":", "1", ">": CGSize(width: 0.33, height: 0)
      default: .zero
      }
    return KeyGlyph(
      text: text, font: font,
      offset: CGSize(width: nudge.width, height: baseline + drop * scale + nudge.height))
  }
}

struct KoreanKeys: View {
  let page: KeyboardPage
  let shifted: Bool
  let layout: KeyLayout
  let pressed: Set<KeyboardKey>
  let category: EmojiCategory
  /// 스페이스를 길게 눌러 커서를 옮기는 동안에는 기본 자판처럼 글자를 숨기고 키를 흐리게 합니다.
  var movesCursor = false
  private var fade: Animation { .easeOut(duration: movesCursor ? 0.24 : 0.2) }
  private var compact: Bool { layout.screen.compact }
  /// 홈 버튼이 있는 기종의 기본 자판은 가로 방향에서도 아이콘을 줄이지 않습니다.
  private var smallIcons: Bool { compact && !layout.screen.globe }

  var body: some View {
    let keys = layout.rows.flatMap { $0 }
    ZStack(alignment: .topLeading) {
      Color.clear
      ForEach(keys) { key in
        Group { if page == .emoji { barLabel(key.id) } else { label(key.id) } }
          .foregroundColor(ink(key.id))
          .opacity(movesCursor ? 0 : 1).animation(fade, value: movesCursor)
          .frame(width: key.frame.width, height: key.labelHeight ?? key.frame.height)
          .frame(height: key.frame.height, alignment: .top)
          .background(background(key.id))
          .offset(x: key.frame.minX, y: key.frame.minY)
      }
      ForEach(keys.filter { pressed.contains($0.id) }) { key in
        if case .character(let character) = key.id {
          popup(character, layout.popup(for: key.frame))
        }
      }
    }.frame(width: layout.screen.width, height: layout.screen.height).accessibilityHidden(true)
  }

  @ViewBuilder private func background(_ key: KeyboardKey) -> some View {
    if page == .emoji {
      if key == .category(category) {
        Circle().fill(Color.selectedCategory).frame(width: 30, height: 30)
      }
    } else {
      RoundedRectangle(cornerRadius: 8, style: .continuous).fill(fill(key))
        // 기본 자판처럼 누르고 있던 스페이스의 눌린 색은 바로 지웁니다.
        .animation(key == .space ? nil : fade, value: movesCursor)
    }
  }

  /// 누른 글자가 손가락에 가리지 않도록 키 위에 크게 보여 줍니다.
  private func popup(_ character: Character, _ frame: CGRect) -> some View {
    KeyGlyph.of(character, .popup).view
      .frame(width: frame.width, height: frame.height)
      .background(
        RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.popover)
          .shadow(color: .black.opacity(0.09), radius: 13, y: 3)
      )
      .foregroundColor(.keyInk)
      .offset(x: frame.minX, y: frame.minY)
  }

  @ViewBuilder private func label(_ key: KeyboardKey) -> some View {
    let down = pressed.contains(key)
    switch key {
    case .character(let character):
      KeyGlyph.of(character, compact ? .compactKey : .key).view
    case .space:
      // 기본 자판처럼 지금 쓰는 언어를 작게 보여 줍니다.
      Text("한").font(.system(size: 13.5)).foregroundColor(.language)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
        .padding(.trailing, 5).padding(.bottom, layout.screen.cut > 0 ? 2.67 : 3)
    case .korean: Text("한글").font(.system(size: 14))
    case .symbol:
      Text("#+=").font(Font(KeyGlyph.Face.raised.font(13, .medium))).kerning(0.6).offset(y: -0.67)
    case .number:
      Text("123").font(.system(size: page == .korean ? (smallIcons ? 15.6 : 18) : 15))
        .offset(
          x: page == .korean && !compact ? 0.67 : 0, y: page == .korean && !compact ? -0.67 : 0)
    case .shift: icon(shifted || down ? "shift.fill" : "shift").offset(y: compact ? -0.33 : 0.5)
    case .delete: icon(down ? "delete.left.fill" : "delete.left").offset(y: compact ? -0.33 : 0.5)
    case .enter: icon("return").offset(y: compact ? 0.33 : 0.5)
    case .nextKeyboard: icon("globe")
    case .emoji:
      // 기본 자판의 테두리가 이모지 패널의 같은 아이콘보다 굵습니다.
      KeyboardIcon.categoryPeople.tinted(smallIcons ? 27 : 28)
        .overlay(Circle().strokeBorder(lineWidth: 1.25).frame(width: smallIcons ? 18.2 : 18.9))
        .offset(y: compact ? -1 : -1.17)
    case .category: EmptyView()
    }
  }

  private func icon(_ name: String) -> some View {
    Image(systemName: name).font(.system(size: smallIcons ? 18 : 19))
  }

  /// 이모지 패널의 아랫줄은 iOS 기본 이모지 자판처럼 배경 없이 글자와 아이콘만 그립니다.
  @ViewBuilder private func barLabel(_ key: KeyboardKey) -> some View {
    switch key {
    case .korean: Text("한글").font(.system(size: 14)).fixedSize()
    case .delete:
      Image(systemName: pressed.contains(key) ? "delete.left.fill" : "delete.left")
        .font(.system(size: 21))
    case .nextKeyboard: KeyboardIcon.globe.tinted(27)
    case .category(let category): category.icon
    default: EmptyView()
    }
  }

  private func ink(_ key: KeyboardKey) -> Color {
    guard page == .emoji else { return .keyInk }
    switch key {
    case .korean, .nextKeyboard: return .barText
    case .delete: return pressed.contains(key) ? .keyInk : .barIcon
    default: return .keyInk
    }
  }

  private func fill(_ key: KeyboardKey) -> Color {
    if movesCursor { return .cursorKey }
    guard pressed.contains(key) else { return .surface }
    if case .character = key { return .pressedKey }
    return .pressedSpecialKey
  }
}

/// 자판을 숨기는 화면에서 쓰는 키보드 전환 버튼입니다. 자판이 보일 때는 `KeyboardKeysView`의 `globe`를 씁니다.
public struct NextKeyboardButton: View {
  let action: () -> Void
  public init(action: @escaping () -> Void) { self.action = action }
  public var body: some View {
    Button(action: action) { KeyboardIcon.globe.tinted(40).foregroundColor(.keyInk) }
      .buttonStyle(KeyPressStyle()).accessibilityLabel(KeyboardKey.nextKeyboard.name)
  }
}
