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
}
