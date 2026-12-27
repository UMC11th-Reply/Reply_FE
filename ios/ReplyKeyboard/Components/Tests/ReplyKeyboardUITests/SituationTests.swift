import XCTest
@testable import ReplyKeyboardUI

final class SituationTests: XCTestCase {
  func testReasonLimitAllowsDeselectAndReplacement() {
    var value = ReviewClassification(.serious, reason: .hygiene)
    value.toggle(.price)
    XCTAssertFalse(value.canToggle(.taste))
    value.toggle(.taste)
    XCTAssertEqual(value.orderedReasons, [.hygiene, .price])
    value.toggle(.hygiene)
    value.toggle(.taste)
    XCTAssertEqual(value.orderedReasons, [.taste, .price])
  }

  func testReturningToOriginalSelection() {
    let original = ReviewClassification(.praise, reason: .taste)
    var draft = original
    draft.situation = .partial
    XCTAssertNotEqual(draft, original)
    draft.toggle(.taste)
    draft.situation = .praise
    XCTAssertNotEqual(draft, original)
    draft.toggle(.taste)
    XCTAssertEqual(draft, original)
  }
}
