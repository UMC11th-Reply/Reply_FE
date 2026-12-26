import SwiftUI

/// 자판은 키 이벤트만 전달합니다. 조합·삽입·키보드 전환은 확장 컨트롤러에서 처리합니다.
public enum KeyboardKey: Hashable {
  case character(Character)
  case shift, delete, korean, number, symbol, emoji, space, enter, nextKeyboard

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
    }
  }

  var isSpecial: Bool {
    switch self {
    case .character, .space: return false
    default: return true
    }
  }
}

public enum KeyboardPage {
  case korean, number, symbol
}

/// 키의 위치와 크기입니다. 그리기와 터치 판정이 같은 값을 씁니다.
struct KeyLayout {
  struct Item: Identifiable {
    let id: KeyboardKey
    let frame: CGRect
  }

  let rows: [[Item]]
  private let pitch: CGFloat
  /// 첫 줄이 받는 터치 영역의 위쪽 끝입니다.
  private let touchTop: CGFloat

  /// 가로 방향에서는 iOS 기본 자판처럼 줄 간격을 54에서 40으로 줄입니다.
  static func height(compact: Bool) -> CGFloat { compact ? 160 : 220 }

  static func characters(_ page: KeyboardPage, shifted: Bool) -> [String] {
    switch page {
    case .korean:
      return [shifted ? "ㅃㅉㄸㄲㅆㅛㅕㅑㅒㅖ" : "ㅂㅈㄷㄱㅅㅛㅕㅑㅐㅔ", "ㅁㄴㅇㄹㅎㅗㅓㅏㅣ", "ㅋㅌㅊㅍㅠㅜㅡ"]
    case .number: return ["1234567890", "-/:;()₩&@\"", ".,?!'"]
    case .symbol: return ["[]{}#%^*+=", "_\\|~<>$£¥•", ".,?!'"]
    }
  }

  init(page: KeyboardPage, shifted: Bool, globe: Bool, compact: Bool, width: CGFloat) {
    let height: CGFloat = compact ? 32 : 42
    let lineGap: CGFloat = compact ? 8 : 12
    let top: CGFloat = compact ? 4 : 8
    let pitch = height + lineGap
    let gap: CGFloat = 6
    let inner = max(0, width - 6)
    let scale = inner / 364
    let letter = max(0, (inner - gap * 9) / 10)

    // 폭을 정한 키들을 왼쪽부터 6 간격으로 놓습니다.
    func row(_ index: Int, from x: CGFloat, _ keys: [(KeyboardKey, CGFloat)]) -> [Item] {
      var x = x
      return keys.map { key, width in
        defer { x += width + gap }
        return Item(
          id: key,
          frame: CGRect(x: x, y: top + pitch * CGFloat(index), width: width, height: height))
      }
    }

    let letters = Self.characters(page, shifted: shifted).map { $0.map(KeyboardKey.character) }
    let second = letter * CGFloat(letters[1].count) + gap * CGFloat(letters[1].count - 1)
    // 셋째 줄 가운데는 글자 수와 관계없이 같은 폭을 나눠 씁니다.
    let third = 247 * scale
    let thirdKey = (third - gap * CGFloat(letters[2].count - 1)) / CGFloat(letters[2].count)
    let side: KeyboardKey = page == .korean ? .shift : page == .number ? .symbol : .number

    var bottom: [(KeyboardKey, CGFloat)] = [(page == .korean ? .number : .korean, 42 * scale)]
    if globe { bottom.append((.nextKeyboard, 42 * scale)) }
    bottom.append((.emoji, 43 * scale))
    let used = bottom.reduce(91 * scale) { $0 + $1.1 } + gap * CGFloat(bottom.count + 1)
    bottom += [(.space, max(0, inner - used)), (.enter, 91 * scale)]

    rows = [
      row(0, from: 3, letters[0].map { ($0, letter) }),
      row(1, from: 3 + (inner - second) / 2, letters[1].map { ($0, letter) }),
      row(2, from: 3, [(side, 44 * scale)])
        + row(2, from: 3 + 58 * scale, letters[2].map { ($0, thirdKey) })
        + row(2, from: 3 + inner - 44 * scale, [(.delete, 44 * scale)]),
      row(3, from: 3, bottom),
    ]
    self.pitch = pitch
    touchTop = top - lineGap / 2
  }

  /// 키 사이를 눌러도 가장 가까운 키를 돌려줍니다. 자판보다 위쪽이면 없습니다.
  func key(at point: CGPoint) -> KeyboardKey? {
    guard point.y >= 0 else { return nil }
    let index = min(max(0, Int((point.y - touchTop) / pitch)), rows.count - 1)
    return rows[index].min { distance($0.frame, point.x) < distance($1.frame, point.x) }?.id
  }

  private func distance(_ frame: CGRect, _ x: CGFloat) -> CGFloat {
    max(frame.minX - x, x - frame.maxX, 0)
  }
}

public struct KoreanKeys: View {
  let page: KeyboardPage
  let shifted: Bool
  let globe: Bool
  let compact: Bool
  let pressed: Set<KeyboardKey>

  public init(
    page: KeyboardPage = .korean, shifted: Bool = false, globe: Bool = false,
    compact: Bool = false, pressed: Set<KeyboardKey> = []
  ) {
    self.page = page
    self.shifted = shifted
    self.globe = globe
    self.compact = compact
    self.pressed = pressed
  }

  public var body: some View {
    GeometryReader { proxy in
      let layout = KeyLayout(
        page: page, shifted: shifted, globe: globe, compact: compact, width: proxy.size.width)
      let keys = layout.rows.flatMap { $0 }
      ZStack(alignment: .topLeading) {
        ForEach(keys) { key in
          label(key.id).foregroundColor(ink(key.id))
            .frame(width: key.frame.width, height: key.frame.height)
            .background(
              RoundedRectangle(cornerRadius: 5).fill(fill(key.id))
                .shadow(color: .black.opacity(0.3), radius: 0, y: 1)
            )
            .position(x: key.frame.midX, y: key.frame.midY)
        }
        ForEach(keys.filter { pressed.contains($0.id) }) { key in
          if case .character(let character) = key.id {
            bubble(character)
              .position(
                x: min(max(key.frame.midX, 20), proxy.size.width - 20), y: key.frame.minY - 30)
          }
        }
      }
    }.frame(height: KeyLayout.height(compact: compact)).accessibilityHidden(true)
  }

  /// 누른 글자가 손가락에 가리지 않도록 키 위에 크게 보여 줍니다.
  private func bubble(_ character: Character) -> some View {
    Text(String(character)).font(.system(size: 32)).foregroundColor(.keyInk)
      .frame(width: 56, height: 54)
      .background(
        RoundedRectangle(cornerRadius: 10).fill(Color.popover)
          .shadow(color: .black.opacity(0.2), radius: 4, y: 1))
  }

  /// 괄호와 하이픈 같은 기호를 iOS 기본 자판처럼 숫자 높이에 맞춥니다.
  private static let characterFont: Font = {
    let font = UIFont.systemFont(ofSize: 22)
    let feature: [UIFontDescriptor.FeatureKey: Int] = [
      .type: kCaseSensitiveLayoutType, .selector: kCaseSensitiveLayoutOnSelector,
    ]
    return Font(
      UIFont(descriptor: font.fontDescriptor.addingAttributes([.featureSettings: [feature]]), size: 22))
  }()

  /// Figma와 iOS 기본 자판에 맞춰 아래로 치우쳐 보이는 글자를 올립니다.
  private func lift(_ character: Character) -> CGFloat {
    if "ㅠㅜㅡ".contains(character) { return 6 }
    return character.isLetter ? 0 : 3
  }

  @ViewBuilder private func label(_ key: KeyboardKey) -> some View {
    switch key {
    case .character(let character):
      Text(String(character)).font(Self.characterFont).padding(.bottom, lift(character))
    case .space: Text("스페이스").font(.system(size: 16)).padding(.bottom, 4)
    case .korean: Text("한글").font(.system(size: 16))
    case .symbol: Text("#+=").font(.system(size: 16))
    case .shift: KeyboardIcon.shift.tinted(32)
    case .delete: KeyboardIcon.delete.tinted(32)
    case .number: KeyboardIcon.number.tinted(32)
    case .emoji: KeyboardIcon.emoji.tinted(32)
    case .enter: KeyboardIcon.enter.tinted(32)
    case .nextKeyboard: KeyboardIcon.globe.tinted(32)
    }
  }

  private func ink(_ key: KeyboardKey) -> Color { key == .shift && shifted ? .black : .keyInk }

  private func fill(_ key: KeyboardKey) -> Color {
    if key == .shift, shifted { return .white }
    let down = pressed.contains(key)
    if key == .space { return down ? .pressedSpace : .surface }
    if key.isSpecial { return down ? .pressedSpecialKey : .specialKey }
    return down ? .pressedKey : .surface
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
