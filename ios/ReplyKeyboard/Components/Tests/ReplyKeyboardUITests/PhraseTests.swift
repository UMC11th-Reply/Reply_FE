import XCTest
@testable import ReplyKeyboardUI

final class PhraseTests: XCTestCase {
  func testExamplesFollowCategoryOrderAndLimits() {
    let categories = PhraseCategory.examples
    XCTAssertEqual(categories.map(\.name), ["칭찬", "불만", "요구", "재주문 감사"])
    for category in categories {
      XCTAssertLessThanOrEqual(category.name.count, 10)
      XCTAssertTrue((1...10).contains(category.phrases.count), category.name)
      XCTAssertEqual(Set(category.phrases).count, category.phrases.count, category.name)
      XCTAssertTrue(category.phrases.allSatisfy { (1...100).contains($0.count) }, category.name)
    }
  }

  func testSelectingTabChangesPhrases() {
    var tabs = PhraseTabs(PhraseCategory.examples)
    XCTAssertEqual(tabs.categories[tabs.selected].name, "칭찬")
    XCTAssertEqual(tabs.phrases, PhraseCategory.examples[0].phrases)

    for (index, category) in PhraseCategory.examples.enumerated().reversed() {
      tabs.selected = index
      XCTAssertEqual(tabs.phrases, category.phrases, category.name)
    }
  }

  func testEmptyCategoriesHaveNoPhrases() {
    XCTAssertEqual(PhraseTabs([]).phrases, [])
    XCTAssertEqual(PhraseTabs([PhraseCategory("새 탭", phrases: [])]).phrases, [])
  }
}
