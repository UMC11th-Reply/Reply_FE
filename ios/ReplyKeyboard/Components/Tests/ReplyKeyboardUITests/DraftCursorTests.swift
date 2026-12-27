import XCTest
@testable import ReplyKeyboardUI

final class DraftCursorTests: XCTestCase {
    func testCancelFromMiddleTracksForwardBackwardAndReturn() {
        var cursor = DraftCursor()
        cursor.request(2, before: "초안", after: "😊")
        XCTAssertEqual(cursor.progress(before: "초안", after: "😊"), .waiting)
        XCTAssertEqual(cursor.progress(before: "", after: ""), .waiting)
        XCTAssertEqual(cursor.confirmedOffset, 0)
        XCTAssertEqual(cursor.progress(before: "초안😊", after: ""), .arrived)
        XCTAssertEqual(cursor.requestedOffset, 2)

        cursor.request(-4, before: "초안😊", after: "")
        XCTAssertEqual(cursor.confirmedOffset, 2)
        XCTAssertEqual(cursor.progress(before: "", after: "초안"), .arrived)
        XCTAssertEqual(cursor.requestedOffset, -2)

        cursor.request(4, before: "", after: "초안", endContext: "😊")
        XCTAssertEqual(cursor.confirmedOffset, -2)
        XCTAssertEqual(cursor.progress(before: "다른 글", after: ""), .changed)
        XCTAssertEqual(cursor.progress(before: "😊", after: ""), .arrived)
        XCTAssertEqual(cursor.requestedOffset, 2)
    }

    func testChangedContextDoesNotConfirmMovement() {
        var cursor = DraftCursor()
        cursor.request(-2, before: "초안", after: "")
        XCTAssertEqual(cursor.progress(before: "", after: "수정"), .changed)
    }
}
