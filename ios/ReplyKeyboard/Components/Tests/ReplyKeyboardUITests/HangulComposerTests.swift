import ReplyKeyboardUI
import XCTest

final class HangulComposerTests: XCTestCase {
  /// `<`는 지우기입니다. 조합 중인 글자가 없으면 앞 글자를 통째로 지웁니다.
  private func typed(_ keys: String) -> String {
    var composer = HangulComposer()
    var text = ""
    for key in keys {
      if key != "<" {
        text += composer.append(key)
      } else if composer.text.isEmpty {
        text = String(text.dropLast())
      } else {
        composer.deleteLastKey()
      }
    }
    return text + composer.text
  }

  private func check(_ cases: [(String, String)], line: UInt = #line) {
    for (keys, expected) in cases { XCTAssertEqual(typed(keys), expected, keys, line: line) }
  }

  func testVowels() {
    check([
      ("ㄱㅗㅏ", "과"), ("ㅇㅗㅐ", "왜"), ("ㅇㅗㅣ", "외"), ("ㅇㅜㅓ", "워"), ("ㅇㅜㅔㄴ", "웬"),
      ("ㅇㅜㅣ", "위"), ("ㅇㅡㅣ", "의"), ("ㅇㅖㅇㅛ", "예요"), ("ㅗㅏ", "ㅘ"), ("ㅏㄱㅏ", "ㅏ가"),
    ])
  }

  func testFinals() {
    check([
      ("ㄷㅏㄹㄱ", "닭"), ("ㄷㅏㄹㄱㅇㅣ", "닭이"), ("ㄷㅏㄹㄱㅣ", "달기"), ("ㄱㅏㅂㅅ", "값"),
      ("ㄱㅏㅂㅅㅣ", "갑시"), ("ㅇㅓㅂㅅㅇㅓ", "없어"), ("ㅇㅏㄴㅎㅇㅏ", "않아"), ("ㅎㅏㄴㄱㅡㄹ", "한글"),
      ("ㄹㅣㅂㅠ", "리뷰"),
    ])
  }

  func testDoubleConsonants() {
    check([
      ("ㅃㅏㅇ", "빵"), ("ㅂㅏㄲ", "밖"), ("ㅇㅣㅆㅇㅓ", "있어"), ("ㅇㅣㅆㅓ", "이써"), ("ㄱㅏㄸㅏ", "가따"),
      ("ㄲㅐㄲㅡㅅ", "깨끗"), ("ㅋㅋㅋ", "ㅋㅋㅋ"), ("ㅠㅠ", "ㅠㅠ"), ("ㄱㅅㅏ", "ㄱ사"),
    ])
  }

  func testAcceptsOnlyHangul() {
    for key in "ㄱㄲㅎㅏㅒㅣ" { XCTAssertTrue(HangulComposer.accepts(key), String(key)) }
    for key in "1'.a😀 " { XCTAssertFalse(HangulComposer.accepts(key), String(key)) }
  }

  func testDelete() {
    check([
      ("ㄷㅏㄹㄱ<", "달"), ("ㄱㅗㅏ<", "고"), ("ㄱㅏㄴ<<<", ""), ("ㄱㅏㄴㅏ<<<", ""), ("ㄱㅏㄴㅏ<ㅣ", "가니"),
    ])
  }
}
