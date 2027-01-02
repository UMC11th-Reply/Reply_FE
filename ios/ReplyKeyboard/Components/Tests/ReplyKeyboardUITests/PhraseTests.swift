import XCTest
@testable import ReplyKeyboardUI

final class PhraseTests: XCTestCase {
  func testDefaultsAreTheConfirmedPhrases() {
    let expected = [
      (
        "칭찬",
        ["맛있게 드셔 주셔서 감사해요! 또 찾아 주세요 :)", "좋은 리뷰 남겨 주셔서 힘이 나요. 감사합니다!"]
      ),
      (
        "불만",
        [
          "불편을 드려 정말 죄송합니다. 말씀해 주신 부분은 바로 확인하겠습니다.",
          "기대에 미치지 못해 죄송합니다. 더 나은 모습으로 보답하겠습니다.",
        ]
      ),
      (
        "요구",
        ["소중한 의견 감사합니다. 말씀해 주신 내용은 꼭 살펴보겠습니다.", "좋은 제안 고맙습니다. 반영할 수 있는지 확인해 보겠습니다."]
      ),
      (
        "재주문 감사",
        ["다시 찾아 주셔서 정말 감사합니다. 늘 한결같이 준비하겠습니다.", "또 들러 주셔서 힘이 납니다. 다음에도 잘 부탁드려요 :)"]
      ),
    ]
    XCTAssertEqual(PhraseCategory.defaults.map(\.name), expected.map(\.0))
    XCTAssertEqual(PhraseCategory.defaults.map(\.phrases), expected.map(\.1))
  }

  func testSelectingTabChangesPhrases() {
    var tabs = PhraseTabs(PhraseCategory.defaults)
    XCTAssertEqual(tabs.categories[tabs.selected].name, "칭찬")
    XCTAssertEqual(tabs.phrases, PhraseCategory.defaults[0].phrases)

    for (index, category) in PhraseCategory.defaults.enumerated().reversed() {
      tabs.selected = index
      XCTAssertEqual(tabs.phrases, category.phrases, category.name)
    }
  }

  func testEmptyCategoriesHaveNoPhrases() {
    XCTAssertEqual(PhraseTabs([]).phrases, [])
    XCTAssertEqual(PhraseTabs([PhraseCategory("새 탭", phrases: [])]).phrases, [])
  }
}
