import ReplyKeyboardUI
import XCTest

final class DraftRestoreTests: XCTestCase {
  private let document = UUID()

  func testRestoresOnlyInTheSameDocument() {
    XCTAssertTrue(DraftRestore.allows(saved: document, current: document, secure: false))
    XCTAssertFalse(DraftRestore.allows(saved: document, current: UUID(), secure: false))
  }

  func testDoesNotRestoreInAnUnknownDocument() {
    XCTAssertFalse(DraftRestore.allows(saved: document, current: nil, secure: false))
  }

  func testDoesNotRestoreInASecureField() {
    XCTAssertFalse(DraftRestore.allows(saved: document, current: document, secure: true))
  }
}
