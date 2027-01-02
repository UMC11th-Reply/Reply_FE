import XCTest
@testable import ReplyKeyboardUI

/// 앱이 저장하는 값과 같은 문자열을 씁니다. 앱 쪽은 `test/phrase_repository_test.dart`가 확인합니다.
final class SavedPhrasesTests: XCTestCase {
  private func account(_ id: String?, expired: Bool = false) -> String {
    let id = id.map { "\"\($0)\"" } ?? "null"
    return "{\"version\":1,\"accountId\":\(id),\"expired\":\(expired)}"
  }

  private func categories(_ text: String) -> String {
    """
    {"version":1,"categories":[{"id":"a","name":"내 문구","phrases":[{"id":"1","text":"\(text)"}]}]}
    """
  }

  /// 초기 기본 문구면 nil입니다.
  private func shown(_ values: [String: String]) -> [String]? {
    let shown = PhraseCategory.saved { values[$0] }
    if shown.map(\.phrases) == PhraseCategory.defaults.map(\.phrases) { return nil }
    return shown.flatMap(\.phrases)
  }

  func testShowsPhrasesOfTheSavedAccountOnly() {
    var values = [
      "phrase_categories/1": categories("가 계정"),
      "phrase_categories/2": categories("나 계정"),
      "phrase_categories": categories("계정을 나누기 전 문구"),
    ]
    XCTAssertNil(shown(values), "로그인한 적 없음")
    values["phrase_account"] = account("1")
    XCTAssertEqual(shown(values), ["가 계정"])
    values["phrase_account"] = account("1", expired: true)
    XCTAssertEqual(shown(values), ["가 계정"], "자동 만료는 직전 계정")
    values["phrase_account"] = account(nil)
    XCTAssertNil(shown(values), "직접 로그아웃")
    values["phrase_account"] = account("2")
    XCTAssertEqual(shown(values), ["나 계정"])
    values["phrase_account"] = account("3")
    XCTAssertNil(shown(values), "저장한 적 없는 계정")
  }

  func testReadsTheKeyTheAppWrites() {
    let key = "phrase_categories/a%2Fb%20%EA%B0%80"
    XCTAssertEqual(shown(["phrase_account": account("a/b 가"), key: categories("문구")]), ["문구"])
  }

  func testDamagedValuesFallBackToDefaults() {
    let key = "phrase_categories/1"
    for broken in ["", "{깨진 값", "[1]", "{\"version\":99,\"accountId\":\"1\"}", account("")] {
      XCTAssertNil(shown(["phrase_account": broken, key: categories("문구")]), broken)
    }
    for broken in ["", "{깨진 값", "{\"version\":1,\"categories\":[]}", "{\"version\":1,\"categories\":[null]}"] {
      XCTAssertNil(shown(["phrase_account": account("1"), key: broken]), broken)
    }
  }

  /// 앱이 로그아웃으로 보는 값이면 키보드도 계정 문구를 보여 주지 않습니다.
  func testAccountWithoutBooleanExpiredFallsBackToDefaults() {
    let key = "phrase_categories/1"
    for expired in ["", ",\"expired\":null", ",\"expired\":0", ",\"expired\":1", ",\"expired\":\"false\""] {
      let broken = "{\"version\":1,\"accountId\":\"1\"\(expired)}"
      XCTAssertNil(shown(["phrase_account": broken, key: categories("문구")]), broken)
    }
  }

  func testKeepsOrderAndSkipsUnreadableItems() {
    let saved = """
      {"version":1,"categories":[{"name":" ","phrases":[]},{"name":"나","phrases":[{"text":"둘"},{"text":7},"글",{"text":"하나"}]},{"name":"가","phrases":[]}]}
      """
    let shown = PhraseCategory.saved { $0 == "phrase_account" ? account("1") : saved }
    XCTAssertEqual(shown.map(\.name), ["나", "가"])
    XCTAssertEqual(shown.map(\.phrases), [["둘", "하나"], []])
  }
}
