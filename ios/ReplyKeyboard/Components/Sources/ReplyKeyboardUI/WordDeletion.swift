/// 삭제를 오래 누르고 있을 때 한 번에 지울 글자 수를 셉니다.
public enum WordDeletion {
  /// 커서 앞의 두 단어와 그 앞의 띄어쓰기입니다. iOS 기본 자판처럼 이모지는 하나를 한 단어로 봅니다.
  public static func count(before text: String) -> Int {
    let before = Array(text.reversed())
    var rest = before[...]
    for _ in 0..<2 {
      rest = rest.drop { $0.isWhitespace }
      if rest.first?.isEmoji == true {
        rest = rest.dropFirst()
      } else {
        rest = rest.drop { !$0.isWhitespace && !$0.isEmoji }
      }
      rest = rest.drop { $0 == " " }
    }
    return max(1, before.count - rest.count)
  }
}

extension Character {
  /// 숫자나 `©`처럼 글자로도 쓰는 문자는 이모지 표시(FE0F)나 키캡(20E3)이 붙었을 때만 이모지로 봅니다.
  /// 글자 표시(FE0E)가 붙으면 이모지로 보지 않습니다.
  fileprivate var isEmoji: Bool {
    guard !unicodeScalars.contains("\u{FE0E}") else { return false }
    return unicodeScalars.contains {
      $0.properties.isEmojiPresentation || $0 == "\u{FE0F}" || $0 == "\u{20E3}"
    }
  }
}
