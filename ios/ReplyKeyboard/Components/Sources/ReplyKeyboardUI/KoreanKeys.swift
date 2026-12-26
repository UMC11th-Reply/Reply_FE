import SwiftUI

/// 자판은 키 이벤트만 전달합니다. 조합·삽입·키보드 전환은 확장 컨트롤러에서 처리합니다.
public enum KeyboardKey: Equatable {
  case character(Character)
  case shift, delete, number, emoji, space, enter, nextKeyboard
}

public struct KoreanKeys: View {
  let shifted: Bool
  let onKey: (KeyboardKey) -> Void

  public init(shifted: Bool, onKey: @escaping (KeyboardKey) -> Void) {
    self.shifted = shifted
    self.onKey = onKey
  }

  static func rows(shifted: Bool) -> [String] {
    [shifted ? "ㅃㅉㄸㄲㅆㅛㅕㅑㅒㅖ" : "ㅂㅈㄷㄱㅅㅛㅕㅑㅐㅔ", "ㅁㄴㅇㄹㅎㅗㅓㅏㅣ", "ㅋㅌㅊㅍㅠㅜㅡ"]
  }

  private func key<Label: View>(
    _ event: KeyboardKey, _ name: String, special: Bool = false,
    @ViewBuilder label: () -> Label
  ) -> some View {
    Button {
      onKey(event)
    } label: {
      label().frame(maxWidth: .infinity).frame(height: 42)
        .background(
          RoundedRectangle(cornerRadius: 5)
            .fill(special ? Color(rgb: 0xABB0BC) : .white)
            .shadow(color: .black.opacity(0.3), radius: 0, y: 1)
        )
        .contentShape(Rectangle())
    }.buttonStyle(KeyPressStyle()).accessibilityLabel(name)
  }

  private func letters(_ row: String, width: CGFloat) -> some View {
    HStack(spacing: 6) {
      ForEach(Array(row), id: \.self) { letter in
        key(.character(letter), String(letter)) {
          Text(String(letter)).font(.system(size: 22)).foregroundColor(.black)
        }.frame(width: width)
      }
    }
  }

  public var body: some View {
    GeometryReader { proxy in
      let scale = max(0, proxy.size.width - 6) / 364
      let width = max(0, (proxy.size.width - 60) / 10)
      let rows = Self.rows(shifted: shifted)
      VStack(spacing: 12) {
        letters(rows[0], width: width)
        letters(rows[1], width: width)
        HStack(spacing: 0) {
          key(.shift, "쌍자음", special: !shifted) { KeyboardIcon.shift.sized(32) }
            .frame(width: 44 * scale).accessibilityAddTraits(shifted ? .isSelected : [])
          Spacer(minLength: 0)
          letters(rows[2], width: width)
          Spacer(minLength: 0)
          key(.delete, "지우기", special: true) { KeyboardIcon.delete.sized(32) }
            .frame(width: 44 * scale)
        }
        HStack(spacing: 6) {
          key(.number, "숫자", special: true) { KeyboardIcon.number.sized(32) }.frame(
            width: 42 * scale)
          key(.emoji, "이모지", special: true) { KeyboardIcon.emoji.sized(32) }.frame(
            width: 43 * scale)
          key(.space, "스페이스") { Text("스페이스").font(.system(size: 16)).foregroundColor(.black) }
          key(.enter, "줄 바꿈", special: true) { KeyboardIcon.enter.sized(32) }.frame(
            width: 91 * scale)
        }
      }.padding(.horizontal, 3).padding(.vertical, 8)
    }.frame(height: 220)
  }
}

/// iOS가 제공하는 하단 시스템 영역을 제외한 앱 전환 버튼입니다.
public struct NextKeyboardButton: View {
  let action: () -> Void
  public init(action: @escaping () -> Void) { self.action = action }
  public var body: some View {
    Button(action: action) { KeyboardIcon.globe.sized(40) }
      .buttonStyle(KeyPressStyle()).accessibilityLabel("다음 키보드")
  }
}
