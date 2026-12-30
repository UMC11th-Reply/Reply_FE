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

        cursor.request(4, before: "", after: "초안", destination: ("😊", ""))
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

    // MARK: 여러 줄. 앞뒤 글은 iOS 27의 UITextView에서 잰 값입니다.

    /// 앞줄의 끝이나 빈 줄에 도착하면 뒤 글이 비어 있어도 글이 바뀐 것이 아닙니다.
    func testArrivesAtPreviousLineEnd() {
        for line in ["첫째 줄", "\n"] {
            for (before, after) in [("\n", "둘째 줄"), ("\n둘째 줄", "")] {
                var cursor = DraftCursor()
                cursor.request(-before.utf16.count, before: before, after: after)
                XCTAssertEqual(cursor.progress(before: line, after: ""), .arrived)
            }
        }
    }

    /// 줄바꿈을 지나지 않았는데 뒤 글이 사라졌거나 다르면 바뀐 것으로 봅니다.
    func testDetectsRealChangeBetweenLines() {
        var cursor = DraftCursor()
        cursor.request(-4, before: "둘째 줄", after: "")
        XCTAssertEqual(cursor.progress(before: "\n", after: ""), .changed)
        XCTAssertEqual(cursor.progress(before: "\n", after: "셋째 줄"), .changed)
        XCTAssertEqual(cursor.progress(before: "\n", after: "둘째 줄"), .arrived)

        cursor.request(-1, before: "\n", after: "둘째 줄")
        XCTAssertEqual(cursor.progress(before: "첫째 줄", after: "수정"), .changed)

        var probe = DraftCursor()
        XCTAssertEqual(probe.requestTowardEnd(before: "첫째 줄", after: "", isIgnored: false), 1)
        XCTAssertEqual(probe.progress(before: "다른 글\n", after: ""), .changed)
        XCTAssertEqual(probe.progress(before: "\n", after: "둘째 줄"), .arrived)
        XCTAssertEqual(probe.progress(before: "첫째 줄\n", after: "둘째 줄"), .arrived)
    }

    /// 빈 줄로 시작하는 글의 맨 앞에서는 앞뒤가 모두 비어 있습니다. 옮기는 동안 비어 보이는 것과는 잠시 뒤 구분합니다.
    func testArrivesAtLeadingBlankLine() {
        for before in ["\n", "\n안녕하세요"] {
            var cursor = DraftCursor()
            cursor.request(-before.utf16.count, before: before, after: "")
            XCTAssertEqual(cursor.progress(before: "", after: ""), .waiting)
            XCTAssertEqual(cursor.progress(before: "", after: "", settled: true), .arrived)
        }
        var cursor = DraftCursor()
        cursor.request(-5, before: "안녕하세요", after: "")
        XCTAssertEqual(cursor.progress(before: "", after: "", settled: true), .waiting)
    }

    /// 빈 줄이 이어지면 옮겨도 앞뒤 글이 같습니다. 다른 글에서 그대로면 아직 옮겨지지 않은 것입니다.
    func testMovesUpThroughBlankLines() {
        var cursor = DraftCursor()
        cursor.request(-1, before: "\n", after: "")
        XCTAssertEqual(cursor.progress(before: "\n", after: ""), .waiting)
        XCTAssertEqual(cursor.progress(before: "\n", after: "", settled: true), .arrived)
        XCTAssertEqual(cursor.requestedOffset, -1)

        cursor.request(-5, before: "안녕하세요", after: "")
        XCTAssertEqual(cursor.progress(before: "안녕하세요", after: "", settled: true), .waiting)
    }

    /// 여러 줄을 건너 원래 자리로 돌아오면 앞뒤 글이 모두 처음과 맞아야 합니다.
    func testReturnsToStart() {
        var cursor = DraftCursor()
        cursor.request(8, before: "", after: "첫째 줄", destination: ("둘째", " 줄"))
        XCTAssertEqual(cursor.progress(before: "", after: "첫째 줄"), .waiting)
        XCTAssertEqual(cursor.progress(before: "", after: ""), .waiting)
        XCTAssertEqual(cursor.progress(before: "둘째", after: " 줄"), .arrived)
        XCTAssertEqual(cursor.progress(before: "첫째 줄\n둘째", after: " 줄"), .arrived)
        XCTAssertEqual(cursor.progress(before: "둘째", after: ""), .changed)
        XCTAssertEqual(cursor.progress(before: "둘째", after: " 문장"), .changed)
        XCTAssertEqual(cursor.progress(before: "다른", after: " 줄"), .changed)
    }

    /// 어느 자리에서 시작해도 글의 끝을 찾고, 찾는 내내 시작점에서의 거리를 정확히 압니다. 빈 줄이 많아도 같습니다.
    func testFindsEndFromEveryPlace() {
        let texts = [
            "", "\n", "가나", "\n가나", "\n\n가나", "가나\n다라", "가나\n\n\n다라\n\n마", "가나\n", "가나\n\n\n",
            "가" + String(repeating: "\n", count: 30) + "나", String(repeating: "\n", count: 12) + "나",
        ]
        for text in texts {
            for isWeb in [false, true] {
                for start in 0...text.utf16.count {
                    let name = "\(text.debugDescription) \(start) 웹 \(isWeb)"
                    var (place, cursor, isIgnored, moves) = (start, DraftCursor(), false, 0)
                    var shown = context(text, place, isWeb)
                    while let step = cursor.requestTowardEnd(before: shown.0, after: shown.1, isIgnored: isIgnored) {
                        let next = place + step
                        XCTAssertGreaterThanOrEqual(next, 0, name)
                        let isInside = next <= text.utf16.count
                        if isInside { place = next }
                        shown = context(text, place, isWeb)
                        let progress = cursor.progress(before: shown.0, after: shown.1, settled: true)
                        XCTAssertEqual(progress, isInside ? .arrived : .ignored, name)
                        isIgnored = progress == .ignored
                        XCTAssertEqual(isIgnored ? cursor.confirmedOffset : cursor.requestedOffset, place - start, name)
                        moves += 1
                        guard moves < 200 else { return XCTFail(name) }
                    }
                    XCTAssertEqual(place, text.utf16.count, name)
                    XCTAssertEqual(cursor.requestedOffset, place - start, name)
                }
            }
        }
    }

    /// UITextView는 커서가 있는 줄만, Safari는 앞줄까지 알려 줍니다. 뒤 글은 둘 다 줄 끝까지입니다.
    private func context(_ text: String, _ place: Int, _ isWeb: Bool) -> (String, String) {
        let characters = Array(text)
        let (head, tail) = (characters[..<place], characters[place...])
        let after = String(tail.prefix { !$0.isNewline })
        guard !isWeb, let newline = head.lastIndex(of: "\n") else { return (String(head), after) }
        let line = String(head[(newline + 1)...])
        if line.isEmpty { return ("\n", after) }
        return (head[...newline].allSatisfy(\.isNewline) ? "\n" + line : line, after)
    }
}
