import UIKit
import XCTest

@testable import ReplyKeyboardUI

/// 실제 입력창처럼 이동을 늦게 반영하고 앞뒤 글을 일부만 알려 줍니다.
@MainActor
private final class Field: NSObject, UITextDocumentProxy {
  enum Kind {
    /// UTF-16으로 세고, 글 밖으로 나가는 이동은 무시합니다.
    case native
    /// 보이는 글자로 세고 글 끝에서 멈춥니다. 앞뒤 글이 바뀌기 전에도 한 번 알립니다.
    case web
  }

  let kind: Kind
  let units: [UInt16]
  private(set) var cursor: Int
  private(set) var path: [Int]
  var id = UUID()
  /// 커서 앞에서 함께 알려 주는 줄 수입니다.
  var linesBefore = 1
  /// 문장까지만 알려 줍니다.
  var sentencesOnly = false
  /// 아랫줄에서는 첫 줄을 이 글자부터만 알려 줍니다.
  var firstLineStart = 0
  var hidesText = false
  var notifies = true
  /// 이동을 반영하는 데 걸리는 시간입니다.
  var delay: TimeInterval = 0
  /// 이동마다 반영되는 시간이 다르면 보낸 순서대로 적습니다. 다 쓰면 `delay`를 씁니다.
  var delays: [TimeInterval] = []
  /// 이동이 반영될 때까지 앞뒤 글이 비어 보입니다.
  var blanksWhileMoving = false
  /// 기다리던 이동을 마지막 것이 반영될 때 한꺼번에 반영하고 한 번만 알립니다.
  var appliesTogether = false
  private var waiting: [Int] = []
  /// 이동을 받고도 옮기지 않습니다.
  var ignoresMoves = false
  private var moving = 0
  private var isBlank: Bool { hidesText || (blanksWhileMoving && moving > 0) }
  var onChange: () -> Void = {}

  init(_ text: String, cursor: Int, kind: Kind = .native) {
    self.kind = kind
    units = Array(text.utf16)
    self.cursor = cursor
    path = [cursor]
  }

  private func string(_ units: some Sequence<UInt16>) -> String {
    String(decoding: Array(units), as: UTF16.self)
  }

  nonisolated var documentIdentifier: UUID { MainActor.assumeIsolated { id } }

  nonisolated var documentContextBeforeInput: String? {
    MainActor.assumeIsolated {
      if isBlank { return nil }
      let text = string(units[..<cursor])
      if sentencesOnly, let end = text.dropLast(2).range(of: ". ", options: .backwards) {
        return String(text[end.upperBound...])
      }
      let lines = text.split(separator: "\n", omittingEmptySubsequences: false)
      // 줄의 처음에서는 바로 앞 줄바꿈을 알려 줍니다.
      let count = lines.last?.isEmpty == true ? linesBefore + 1 : linesBefore
      var shown = lines.suffix(count).joined(separator: "\n")
      if lines.count > 1, count >= lines.count { shown.removeFirst(firstLineStart) }
      return shown.isEmpty && cursor > 0 ? "\n" : shown
    }
  }

  nonisolated var documentContextAfterInput: String? {
    MainActor.assumeIsolated {
      if isBlank { return nil }
      let line = string(units[cursor...]).split(separator: "\n", omittingEmptySubsequences: false)[0]
      if sentencesOnly, let end = line.range(of: ". ") { return String(line[..<end.upperBound]) }
      return line.isEmpty ? nil : String(line)
    }
  }

  nonisolated func adjustTextPosition(byCharacterOffset offset: Int) {
    MainActor.assumeIsolated {
      if kind == .web { DispatchQueue.main.async { self.onChange() } }
      moving += 1
      let delay = delays.isEmpty ? delay : delays.removeFirst()
      let move = {
        self.moving -= 1
        if self.appliesTogether {
          self.waiting.append(offset)
          guard self.moving == 0 else { return }
          self.waiting.forEach(self.apply)
          self.waiting = []
        } else if !self.ignoresMoves {
          self.apply(offset)
        }
        if self.notifies { self.onChange() }
      }
      if delay > 0 {
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: move)
      } else {
        DispatchQueue.main.async(execute: move)
      }
    }
  }

  private func apply(_ offset: Int) {
    var next = cursor + offset
    if kind == .web {
      var ends = [0]
      for character in string(units) { ends.append((ends.last ?? 0) + character.utf16.count) }
      next = ends[min(max(0, (ends.firstIndex(of: cursor) ?? 0) + offset), ends.count - 1)]
    }
    guard units.indices.contains(next) || next == units.count, next != cursor else { return }
    cursor = next
    path.append(next)
  }

  nonisolated var selectedText: String? { nil }
  nonisolated var documentInputMode: UITextInputMode? { nil }
  nonisolated var hasText: Bool { true }
  nonisolated func setMarkedText(_ markedText: String, selectedRange: NSRange) {}
  nonisolated func unmarkText() {}
  nonisolated func insertText(_ text: String) {}
  nonisolated func deleteBackward() {}
}

@MainActor
final class CursorMoverTests: XCTestCase {
  private let line: CGFloat = 17 * 1.3
  private let letter = ("가" as NSString).size(withAttributes: [.font: UIFont.systemFont(ofSize: 17)]).width

  /// 입력창 하나에서 커서를 옮기는 손가락입니다.
  @MainActor
  private final class Finger {
    let field: Field
    let mover: CursorMover
    var point = CGPoint(x: 200, y: 200)
    private var time: TimeInterval = 1

    init(_ field: Field, lineWidth: CGFloat = 353, fontSize: CGFloat = 17) {
      self.field = field
      mover = CursorMover(proxy: { field }, document: { field.id })
      field.onChange = { [weak mover] in mover?.textDidChange() }
      XCTAssertTrue(mover.start(at: point, lineWidth: lineWidth, fontSize: fontSize))
    }

    /// 이동 비율이 거의 1인 느린 속도로 옮기고 커서가 멈춘 자리를 돌려줍니다.
    @discardableResult
    func drag(_ dx: CGFloat, _ dy: CGFloat = 0, settle: TimeInterval = 0.02) -> Int {
      let steps = max(1, Int(max(abs(dx), abs(dy)) * 2))
      for _ in 0..<steps {
        point.x += dx / CGFloat(steps)
        point.y += dy / CGFloat(steps)
        time += 1
        mover.move(to: point, at: time)
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.0005))
      }
      RunLoop.main.run(until: Date(timeIntervalSinceNow: settle))
      return field.cursor
    }
  }

  private func finger(_ text: String, _ cursor: Int, _ change: (Field) -> Void = { _ in }) -> Finger {
    let field = Field(text, cursor: cursor)
    change(field)
    return Finger(field)
  }

  // MARK: 좌우

  func testMovesByLetterWidth() {
    let finger = finger("가나다라마", 2)
    XCTAssertEqual(finger.drag(letter * 0.4), 2)
    XCTAssertEqual(finger.drag(letter * 0.2), 3)
    XCTAssertEqual(finger.drag(letter), 4)
    XCTAssertEqual(finger.drag(-letter * 2), 2)
    // 지나간 자리를 되돌아가거나 건너뛰지 않습니다.
    XCTAssertEqual(finger.field.path, [2, 3, 4, 3, 2])
  }

  /// 줄 끝에서 더 밀어도 멈춰 있고, 반대로 움직이면 바로 따라옵니다.
  func testStopsAtLineEndsAndTurnsBackAtOnce() {
    let finger = finger("가나다\n라마바\n사", 5)
    XCTAssertEqual(finger.drag(120), 7)
    XCTAssertEqual(finger.drag(-letter), 6)
    XCTAssertEqual(finger.drag(-120), 4)
    XCTAssertEqual(finger.drag(letter), 5)
  }

  // MARK: 상하

  /// 짧은 줄을 지나도 가로 위치를 기억합니다.
  func testMovesBetweenLinesKeepingColumn() {
    for linesBefore in [1, 5] {
      let finger = finger("가나다라마\n바\n사아자차카", 12) { $0.linesBefore = linesBefore }
      XCTAssertEqual(finger.drag(0, -line * 0.4), 12)
      XCTAssertEqual(finger.drag(0, -line * 0.6), 7)
      XCTAssertEqual(finger.drag(0, -line), 4)
      XCTAssertEqual(finger.drag(0, line), 7)
      XCTAssertEqual(finger.drag(0, line, settle: 0.1), 12)
    }
  }

  func testTurnsBackAtOnceAtTopAndBottom() {
    let finger = finger("가나다\n라마바\n사아자", 5)
    XCTAssertEqual(finger.drag(0, -line * 4), 1)
    XCTAssertEqual(finger.drag(0, line * 1.1), 5)
    XCTAssertEqual(finger.drag(0, line * 5, settle: 0.15), 9)
    XCTAssertEqual(finger.drag(0, -line * 1.1), 5)
  }

  func testDiagonalAndCircleFollowFinger() {
    let text = ["가나다라마바사", "아자차카타파하", "거너더러머버서", "어저처커터퍼허", "고노도로모보소"].joined(separator: "\n")
    let diagonal = finger(text, 27)
    XCTAssertEqual(diagonal.drag(letter * 2, -line * 2), 13)
    XCTAssertEqual(diagonal.drag(-letter * 2, line * 2), 27)

    let circle = finger(text, 27)
    var last = CGPoint.zero
    for angle in stride(from: 0.0, through: 2 * .pi, by: .pi / 24) {
      let next = CGPoint(x: sin(angle) * letter * 2, y: (cos(angle) - 1) * line)
      circle.drag(next.x - last.x, next.y - last.y, settle: 0.005)
      last = next
    }
    XCTAssertEqual(circle.drag(0), 27)
    XCTAssertTrue(circle.field.path.contains { $0 < 16 })
  }

  func testBlankLinesAndTrailingNewline() {
    let finger = finger("가나\n\n다라\n", 7)
    XCTAssertEqual(finger.drag(0, -line), 4)
    XCTAssertEqual(finger.drag(0, -line), 3)
    XCTAssertEqual(finger.drag(0, -line), 0)
    XCTAssertEqual(finger.drag(0, line * 3, settle: 0.15), 7)
  }

  // MARK: 자동 줄바꿈

  private let paragraph =
    "안녕하세요 고객님, 소중한 리뷰 남겨 주셔서 진심으로 감사드립니다. 주문하신 메뉴가 입맛에 맞으셨다니 저희도 정말 기쁩니다 😊 "
    + "다만 배달이 예상보다 25분 늦어져 불편을 드린 점은 죄송하게 생각하고 있습니다. 앞으로는 조리 시간을 더 꼼꼼히 확인해서 따뜻한 "
    + "음식을 제때 받아 보실 수 있도록 노력하겠습니다. 다음에도 잊지 않고 찾아 주시면 더 맛있는 음식으로 보답하겠습니다. 감사합니다!"

  /// 실제 입력창이 나눈 줄에서 글자 자리마다의 줄 번호입니다.
  private func lines(of text: String, fontSize: CGFloat, width: CGFloat) -> [Int] {
    let height = UIFont.systemFont(ofSize: fontSize).lineHeight
    return carets(in: text, fontSize: fontSize, width: width).map { $0.isNull ? -1 : Int($0.midY / height) }
  }

  private func columns(of text: String, fontSize: CGFloat, width: CGFloat) -> [CGFloat] {
    carets(in: text, fontSize: fontSize, width: width).map(\.minX)
  }

  private func carets(in text: String, fontSize: CGFloat, width: CGFloat) -> [CGRect] {
    let view = UITextView(frame: CGRect(x: 0, y: 0, width: width + 10, height: 2000))
    view.font = .systemFont(ofSize: fontSize)
    view.textContainerInset = .zero
    view.text = text
    view.layoutIfNeeded()
    return (0...text.utf16.count).map {
      view.position(from: view.beginningOfDocument, offset: $0).map(view.caretRect) ?? .null
    }
  }

  /// 엔터 없는 긴 문단에서도 손가락이 한 줄 움직일 때 커서가 한 줄씩 움직이고 문단 끝으로 튀지 않습니다.
  func testMovesLineByLineInWrappedParagraph() {
    for (fontSize, width) in [(CGFloat(17), CGFloat(353)), (21, 278)] {
      let lines = lines(of: paragraph, fontSize: fontSize, width: width)
      let height = line * fontSize / 17
      for kind in [Field.Kind.native, .web] {
        let field = Field(paragraph, cursor: 110, kind: kind)
        field.sentencesOnly = true
        let finger = Finger(field, lineWidth: width, fontSize: fontSize)
        for step in [-1, -1, 1, 1, 1, 1, -1, -1] {
          let (start, count) = (field.cursor, field.path.count)
          let end = finger.drag(0, height * CGFloat(step), settle: 0.06)
          XCTAssertLessThanOrEqual(abs(lines[end] - lines[start] - step), 1, "\(fontSize) \(start)→\(end)")
          // 모르는 글로 넘어갈 때는 거리를 어림하므로 두 글자까지는 되돌아와 맞춥니다.
          let path = [start] + field.path[count...]
          XCTAssertTrue(zip(path, path.dropFirst()).allSatisfy { ($1 - $0) * step >= -2 }, "\(path)")
        }
        XCTAssertLessThanOrEqual(abs(field.cursor - 110), 3)
      }
    }
  }

  /// 위아래로만 움직이면 커서가 줄 끝이나 처음을 들르지 않고 바로 옆줄로 가며, 가로 위치는 두 글자 안에서 유지됩니다.
  func testVerticalDragGoesStraightToNextLine() {
    let text = paragraph.replacingOccurrences(of: "😊 ", with: "")
    let (rows, x) = (lines(of: text, fontSize: 17, width: 353), columns(of: text, fontSize: 17, width: 353))
    for start in [64, 72, 80, 100, 110] {
      let finger = finger(text, start) { $0.sentencesOnly = true }
      for step in [-1, 1, 1, 1, -1, -1] {
        let (from, count) = (finger.field.cursor, finger.field.path.count)
        let end = finger.drag(0, line * CGFloat(step), settle: 0.06)
        let path = finger.field.path[count...]
        XCTAssertEqual(rows[end], rows[from] + step, "\(start): \(from)→\(end)")
        XCTAssertTrue(path.allSatisfy { rows[$0] == rows[end] }, "\(start): \(from)→\(path)")
        XCTAssertLessThanOrEqual(path.count, 2, "\(start): \(from)→\(path)")
        for stop in path { XCTAssertEqual(x[stop], x[start], accuracy: letter * 2.1, "\(start): \(from)→\(path)") }
      }
    }
  }

  /// 문단을 한 번 지나온 뒤에는 실제 줄을 알아 세 줄을 오가도 가장 가까운 글자에 정확히 놓입니다.
  func testSecondDragKeepsExactColumn() {
    let (rows, x) = (lines(of: paragraph, fontSize: 17, width: 353), columns(of: paragraph, fontSize: 17, width: 353))
    let finger = finger(paragraph, 40) { $0.sentencesOnly = true }
    finger.drag(0, -line * 4, settle: 0.1)
    finger.drag(0, line * 5, settle: 0.1)
    finger.mover.stop()
    XCTAssertTrue(finger.mover.start(at: finger.point, lineWidth: 353, fontSize: 17))
    let (start, count) = (finger.field.cursor, finger.field.path.count)
    for step in [-1, -1, -1, 1, 1, 1] { finger.drag(0, line * CGFloat(step), settle: 0.03) }
    let path = Array(finger.field.path[count...])
    XCTAssertEqual(path.count, 6, "\(path)")
    XCTAssertEqual(path.last, start)
    XCTAssertEqual(path.map { rows[$0] - rows[start] }, [-1, -2, -3, -2, -1, 0])
    for stop in path { XCTAssertEqual(x[stop], x[start], accuracy: letter * 0.6, "\(path)") }
  }

  /// 입력창의 글자 크기를 잘못 어림해도 한 줄 움직인 손가락에 문단을 건너뛰지 않습니다.
  func testStaysCloseWhenFontIsDifferent() {
    for (fontSize, width) in [(CGFloat(14), CGFloat(280)), (24, 353)] {
      let lines = lines(of: paragraph, fontSize: fontSize, width: width)
      let finger = finger(paragraph, 110) { $0.sentencesOnly = true }
      for step in [-1, 1, 1, -1] {
        let start = finger.field.cursor
        let end = finger.drag(0, line * CGFloat(step), settle: 0.06)
        XCTAssertLessThanOrEqual(abs(lines[end] - lines[start]), 2, "\(fontSize) \(start)→\(end)")
      }
    }
  }

  func testQuickTurnsInWrappedParagraphLeaveNoDistance() {
    let finger = finger(paragraph, 110) { $0.sentencesOnly = true }
    for _ in 0..<3 {
      finger.drag(0, -line * 2, settle: 0)
      finger.drag(0, line * 2, settle: 0)
    }
    XCTAssertLessThanOrEqual(abs(finger.drag(0, settle: 0.1) - 110), 2)
  }

  /// 옆으로 움직이면 나뉜 줄의 끝에서 멈추고, 일부러 더 밀면 이어지는 줄로 넘어갑니다. 멈춘 동안 민 거리는 남지 않습니다.
  func testStopsAtWrappedLineEndUntilPushed() {
    // 한 줄에 24글자가 들어갑니다.
    let finger = finger(String(repeating: "가", count: 60), 20)
    XCTAssertEqual(finger.drag(letter * 7), 23)
    XCTAssertEqual(finger.drag(-letter * 2), 22)
    XCTAssertEqual(finger.drag(letter * 9), 27)
    XCTAssertEqual(finger.drag(-letter * 6), 24)
  }

  /// 줄 끝에서 비스듬히 움직여도 옆으로 넘어가는 것과 아래로 내려가는 것이 겹쳐 두 줄을 지나지 않습니다.
  func testDiagonalAtWrappedLineEndMovesOneLine() {
    let finger = finger(String(repeating: "가", count: 90), 20)
    XCTAssertEqual(finger.drag(letter * 6, line), 47, "\(finger.field.path)")
    XCTAssertEqual(finger.drag(0, -line), 23, "\(finger.field.path)")
  }

  /// 손가락이 멈추면 커서도 더 움직이지 않습니다.
  func testStopsWithFinger() {
    let finger = finger(paragraph, 110) { $0.sentencesOnly = true }
    for (dx, dy) in [(letter * 3, 0), (0, -line * 2), (-letter * 4, line * 3), (0, line)] {
      finger.drag(dx, dy, settle: 0.03)
      let count = finger.field.path.count
      RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.15))
      XCTAssertEqual(finger.field.path.count, count)
    }
  }

  /// 앞선 이동에서 지나온 글을 기억해, 문단 중간에서 시작해도 실제 줄에 맞춰 움직입니다.
  func testRemembersParagraphFromEarlierDrag() {
    let lines = lines(of: paragraph, fontSize: 17, width: 353)
    let finger = finger(paragraph, 40) { $0.sentencesOnly = true }
    finger.drag(0, -line * 4, settle: 0.1)
    finger.drag(0, line * 5, settle: 0.1)
    let start = finger.field.cursor
    XCTAssertGreaterThan(start, 80)
    finger.mover.stop()
    XCTAssertTrue(finger.mover.start(at: finger.point, lineWidth: 353, fontSize: 17))
    // 줄 끝을 조금 넘겨 밀어도 실제 줄 끝에서 멈춥니다.
    let last = (lines.lastIndex(of: lines[start]) ?? 0)
    XCTAssertGreaterThan(last, start + 3)
    XCTAssertEqual(finger.drag(letter * CGFloat(last - start), settle: 0.03), last)

    finger.mover.reset()
    XCTAssertFalse(finger.mover.isActive)
  }

  /// 앞선 이동 뒤에 글을 지우고 다시 시작하거나 한 줄보다 넓은 글자가 있어도 멈추거나 끝나지 않습니다.
  func testHandlesShortenedTextAndWideCharacters() {
    let sentence = "주문하신 메뉴가 입맛에 맞으셨다니 정말 기쁩니다. "
    let long = "가나다라. " + sentence + String(repeating: "아", count: 60)
    var first = CursorDrag(at: .zero, before: long, after: "", lineWidth: 353, fontSize: 17)
    first.move(to: CGPoint(x: -30, y: 0), at: 1)
    let short = String(long.prefix(20))
    var second = CursorDrag(at: .zero, before: short, after: "", previous: first, lineWidth: 353, fontSize: 17)
    second.move(to: CGPoint(x: 0, y: -line), at: 1)
    XCTAssertLessThanOrEqual(second.step(before: short, after: ""), 0)

    let wide = "가. 나. " + String(repeating: "\u{FDFD}", count: 4)
    var drag = CursorDrag(at: .zero, before: wide, after: wide, lineWidth: 100, fontSize: 40)
    drag.move(to: CGPoint(x: 0, y: -60), at: 1)
    XCTAssertLessThan(drag.step(before: wide, after: wide), 0)
  }

  /// 표처럼 글자가 아닌 내용도 한 줄로 지나가고, 문단에서 바로 건너뛰지 않습니다.
  func testReachesTableOnlyLineByLine() {
    let text = paragraph + "\n\n\u{FFFC}\n표 아래"
    let table = paragraph.utf16.count + 2
    let finger = finger(text, 110) { $0.sentencesOnly = true }
    XCTAssertLessThan(finger.drag(0, line * 3, settle: 0.06), paragraph.utf16.count)
    finger.drag(0, line * 3, settle: 0.1)
    // 빈 줄과 표를 차례로 지납니다.
    let path = finger.field.path
    XCTAssertTrue(path.contains(table - 1), "\(path)")
    XCTAssertTrue(path.contains(table) || path.contains(table + 1), "\(path)")
    XCTAssertEqual(path, path.sorted())
    XCTAssertLessThan(finger.drag(0, -line * 4, settle: 0.1), paragraph.utf16.count)
  }

  // MARK: 앱에 따라 다른 입력창

  /// 앱이 문장까지만 알려 줘도 옆 문장으로 이어집니다.
  func testPassesSentences() {
    let finger = finger("가나. 다라. 마바.", 5) { $0.sentencesOnly = true }
    finger.drag(200)
    XCTAssertEqual(finger.drag(60), 11)
    finger.drag(-200)
    XCTAssertEqual(finger.drag(-60), 0)
  }

  /// 윗줄을 중간부터 알려 주면 그 줄의 시작을 몰라 몇 글자 어긋날 수 있지만, 중간에 다른 자리를 들르지 않고 제자리로 돌아옵니다.
  func testKeepsColumnWhenLineAboveIsCut() {
    let finger = finger("가나. 다라마\n바사아자", 10) {
      $0.linesBefore = 2
      $0.firstLineStart = 4
    }
    XCTAssertEqual(finger.drag(0, -line), 6)
    XCTAssertEqual(finger.drag(0, line), 10)
    XCTAssertEqual(finger.field.path, [10, 6, 10])
    // 중간부터 받은 줄에서 시작해도 좌우로 이어서 움직입니다.
    let cut = self.finger("가나. 다라마", 6) { $0.sentencesOnly = true }
    XCTAssertEqual(cut.drag(-letter), 5)
    XCTAssertEqual(cut.drag(-letter * 2.7), 1)
    XCTAssertEqual(cut.drag(letter * 5), 7)
  }

  /// 여러 단위로 된 이모지도 한 글자씩 지나갑니다.
  func testPassesWholeEmoji() {
    let text = "가👨‍👩‍👧❤️👍👍1!"
    var ends = [0]
    for character in text { ends.append((ends.last ?? 0) + character.utf16.count) }
    for kind in [Field.Kind.native, .web] {
      let finger = Finger(Field(text, cursor: 0, kind: kind))
      for _ in 0..<60 { finger.drag(3, settle: 0.003) }
      XCTAssertEqual(finger.field.path.filter(ends.contains), ends)
      // 단위를 알아낸 뒤에는 이모지 가운데에 서지 않습니다.
      let count = finger.field.path.count
      for _ in 0..<60 { finger.drag(-3, settle: 0.003) }
      XCTAssertEqual(Array(finger.field.path[count...]), Array(ends.reversed().dropFirst()))
    }
  }

  func testMovesBetweenLinesWithEmoji() {
    let text = "👍👍👍👍\n나\n👨‍👩‍👧👍다"
    for kind in [Field.Kind.native, .web] {
      let finger = Finger(Field(text, cursor: text.utf16.count, kind: kind))
      finger.drag(0, -line)
      XCTAssertEqual(finger.drag(0), 10)
      let top = finger.drag(0, -line)
      XCTAssertTrue([4, 6].contains(top), "\(top)")
      finger.drag(0, line * 2)
      XCTAssertEqual(finger.drag(0, settle: 0.15), text.utf16.count)
    }
  }

  func testMovesWithoutNotificationsOrText() {
    let silent = finger("가나다\n라마바", 5) { $0.notifies = false }
    XCTAssertEqual(silent.drag(0, -line, settle: 0.4), 1)
    let hidden = finger("가나다", 1) { $0.hidesText = true }
    XCTAssertEqual(hidden.drag(letter, settle: 0.3), 2)
    XCTAssertEqual(hidden.drag(-letter, settle: 0.3), 1)
    let empty = finger("", 0)
    XCTAssertEqual(empty.drag(50, -50, settle: 0.3), 0)
  }

  /// 글을 알려 주지 않는 입력창에서 정확히 반 글자만 움직이면 커서가 앞뒤로 오가지 않습니다.
  func testHalfLetterWithoutTextDoesNotOscillate() {
    for half in [letter / 2, -letter / 2] {
      var drag = CursorDrag(at: .zero, before: "", after: "", lineWidth: 353, fontSize: 17)
      drag.blindDistance = half
      XCTAssertEqual(drag.step(before: "", after: ""), 0)
      drag.blindDistance = half * 1.01
      XCTAssertEqual(drag.step(before: "", after: ""), half > 0 ? 1 : -1)
      XCTAssertEqual(drag.step(before: "", after: ""), 0)
    }
  }

  // MARK: 끝내기

  /// 끝낸 뒤에는 옮기기 전의 앞뒤 글도 남기지 않습니다.
  func testForgetsTextWhenStoppedOrReset() {
    for end in [{ $0.stop() }, { $0.reset() }] as [(CursorMover) -> Void] {
      let finger = finger("가나다", 3)
      finger.drag(-letter)
      XCTAssertNotNil(finger.mover.textBeforeMove)
      end(finger.mover)
      XCTAssertNil(finger.mover.textBeforeMove)
    }
  }

  func testStopsInAnotherDocumentAndWhenCancelled() {
    let other = finger("가나다", 3)
    other.drag(-letter)
    other.field.id = UUID()
    XCTAssertEqual(other.drag(-letter), 2)
    XCTAssertFalse(other.mover.isActive)

    let stopped = finger("가나다", 3)
    stopped.point.x -= 40
    stopped.mover.move(to: stopped.point, at: 5)
    stopped.mover.stop()
    let cursor = stopped.drag(-40)
    XCTAssertGreaterThanOrEqual(cursor, 0)
    XCTAssertEqual(stopped.field.path.count, 2, "이미 보낸 이동 뒤에는 더 옮기지 않습니다")
  }

  /// 이미 보낸 이동이 반영된 뒤에 다음 동작을 하고, 남은 거리는 버립니다.
  func testStopThenWaitsForSentMove() {
    /// 이동 하나를 보내고 반영되기 전에 끝냅니다.
    func stopRightAfterMove(_ change: (Field) -> Void = { _ in }) -> (Finger, () -> [Int]) {
      let finger = finger("가나다", 3, change)
      var cursors: [Int] = []
      finger.point.x -= letter
      finger.mover.move(to: finger.point, at: 5)
      finger.mover.stop { [field = finger.field] in cursors.append(field.cursor) }
      XCTAssertEqual(cursors, [])
      return (finger, { cursors })
    }
    func wait(_ seconds: TimeInterval) { RunLoop.main.run(until: Date(timeIntervalSinceNow: seconds)) }

    let (moved, movedCursors) = stopRightAfterMove()
    wait(0.1)
    let cursor = moved.field.cursor
    XCTAssertLessThan(cursor, 3)
    XCTAssertEqual(movedCursors(), [cursor])
    wait(0.4)
    XCTAssertEqual(movedCursors(), [cursor], "한 번만 부릅니다")
    XCTAssertEqual(moved.field.path.count, 2)

    // 앱이 알려 주지 않아도 이어 갑니다.
    let (silent, silentCursors) = stopRightAfterMove { $0.notifies = false }
    wait(0.5)
    XCTAssertEqual(silentCursors(), [silent.field.cursor])

    // 그 사이 다른 키를 누르거나 입력창이 바뀌면 하지 않습니다.
    let (stopped, stoppedCursors) = stopRightAfterMove()
    stopped.mover.stop()
    let (other, otherCursors) = stopRightAfterMove()
    other.field.id = UUID()
    wait(0.5)
    XCTAssertEqual(stoppedCursors(), [])
    XCTAssertEqual(otherCursors(), [])

    // 기다릴 이동이 없으면 바로 합니다.
    var isCalled = false
    finger("가나다", 3).mover.stop { isCalled = true }
    XCTAssertTrue(isCalled)
  }

  /// 왼쪽으로 한 글자 옮기고 `pause`만큼 지난 뒤 끝냅니다. 다음 동작을 부를 때마다 그때의 커서 자리를 남깁니다.
  private func stopAfterMove(
    pause: TimeInterval, _ change: (Field) -> Void
  ) -> (finger: Finger, cursors: () -> [Int]) {
    let finger = finger("안녕하세요", 5, change)
    var cursors: [Int] = []
    finger.point.x -= letter * 0.7
    finger.mover.move(to: finger.point, at: 5)
    wait(pause)
    finger.mover.stop { [field = finger.field] in cursors.append(field.cursor) }
    return (finger, { cursors })
  }

  private func wait(_ seconds: TimeInterval) {
    RunLoop.main.run(until: Date(timeIntervalSinceNow: seconds))
  }

  /// 다음 이동을 기다리는 0.1초가 지났어도 앞선 이동이 반영되지 않았으면 기다립니다.
  func testStopThenWaitsForLateMove() {
    let times = [(0.09, 0.06), (0.11, 0.06), (0.16, 0.06), (0.16, 0.12), (0.35, 0.12), (0.45, 0.32), (0.6, 0.02)]
    for blanks in [false, true] {
      for notifies in [true, false] {
        for (delay, pause) in times {
          let name = "반영 \(delay) 누름 \(pause) 빈 글 \(blanks) 알림 \(notifies)"
          let (finger, cursors) = stopAfterMove(pause: pause) {
            $0.delay = delay
            $0.blanksWhileMoving = blanks
            $0.notifies = notifies
          }
          XCTAssertEqual(cursors(), [], name)
          wait(delay - pause + 0.12)
          XCTAssertEqual(cursors(), [4], name)
          XCTAssertEqual(finger.field.path, [5, 4], name)
        }
      }
    }
  }

  /// 앞선 이동이 반영되기 전에 하나 더 보냈으면 둘 다 반영된 뒤에 부릅니다.
  func testStopThenWaitsForEveryLateMove() {
    for blanks in [false, true] {
      let finger = finger("안녕하세요", 5) {
        $0.delay = 0.16
        $0.blanksWhileMoving = blanks
      }
      var cursors: [Int] = []
      finger.point.x -= letter
      finger.mover.move(to: finger.point, at: 5)
      wait(0.12)
      finger.point.x -= letter
      finger.mover.move(to: finger.point, at: 6)
      finger.mover.stop { [field = finger.field] in cursors.append(field.cursor) }
      wait(0.6)
      XCTAssertEqual(finger.field.path.count, 3, "빈 글 \(blanks)")
      XCTAssertEqual(cursors, [finger.field.cursor], "빈 글 \(blanks)")
    }
  }

  /// 앞선 이동이 반영되기 전에 `moves`만큼 차례로 옮기고 끝냅니다. `path`는 다음 동작을 부른 때까지 커서가 지나온 자리입니다.
  private func stopAfterMoves(
    _ text: String, _ cursor: Int, _ moves: [CGFloat], every pause: TimeInterval = 0.12, kind: Field.Kind = .native,
    watching: TimeInterval = 2.4, _ change: (Field) -> Void
  ) -> (path: [Int]?, waited: TimeInterval, wholePath: [Int]) {
    let field = Field(text, cursor: cursor, kind: kind)
    change(field)
    let finger = Finger(field)
    for (index, move) in moves.enumerated() {
      if index > 0 { wait(pause) }
      finger.point.x += letter * move
      finger.mover.move(to: finger.point, at: Double(5 + index))
    }
    let start = Date()
    var result: ([Int], TimeInterval)?
    finger.mover.stop { result = (field.path, Date().timeIntervalSince(start)) }
    wait(watching)
    return (result?.0, result?.1 ?? 0, field.path)
  }

  /// 방향을 바꿔 중간 자리와 마지막 자리가 같아도 모두 반영된 뒤에 부릅니다.
  func testStopThenWaitsForTurnedMoves() {
    for moves in [[1.1, -1.1, 1.1], [1.1, -1.1, 1.1, -1.1, 1.1]] as [[CGFloat]] {
      for (blanks, together) in [(false, false), (false, true), (true, false)] {
        // 한꺼번에 보이면 앞선 이동만 반영된 것과 화면이 같을 수 있어 2초까지 기다립니다. 그 밖에는 바로 부릅니다.
        let isUnclear = together || blanks
        let result = stopAfterMoves("가나다라마바사", 3, moves, watching: isUnclear ? 2.9 : 1) {
          $0.delay = 0.6
          $0.blanksWhileMoving = blanks
          $0.appliesTogether = together
        }
        let name = "\(moves.count)개 빈 글 \(blanks) 한꺼번에 \(together) \(result)"
        XCTAssertEqual(result.wholePath.count, moves.count + 1, name)
        XCTAssertEqual(result.path, result.wholePath, name)
        XCTAssertLessThan(result.waited, isUnclear ? 2.8 : 0.75, name)
      }
    }
  }

  /// 이동마다 반영되는 시간이 달라 다음 이동이 한참 뒤에 반영돼도 기다리고, 모두 반영되면 바로 부릅니다.
  func testStopThenWaitsForUnevenMoves() {
    let cases: [(moves: [CGFloat], delays: [TimeInterval])] = [
      ([1.1, -1.1, 1.1], [0.3, 0.9, 0.9]), ([1.1, -1.1, 1.1], [0.3, 0.3, 1.5]),
      ([1.1, -1.1, 1.1, -1.1, 1.1], [0.55, 0.55, 1.3, 1.3, 1.3]), ([1.1, 1.1], [0.3, 1.4]),
    ]
    for (moves, delays) in cases {
      let result = stopAfterMoves("가나다라마바사", 3, moves) { $0.delays = delays }
      let name = "\(moves) \(delays) \(result)"
      XCTAssertEqual(result.wholePath.count, moves.count + 1, name)
      XCTAssertEqual(result.path, result.wholePath, name)
      XCTAssertLessThan(result.waited, (delays.last ?? 0) + 0.15, name)
    }
  }

  /// 글이 비어 보이는 동안 보낸 이동도 글의 끝을 넘지 않으면 무시된 것으로 보지 않습니다.
  func testStopThenWaitsForMovesSentWhileTextIsHidden() {
    let result = stopAfterMoves("가나다라마바사", 3, [1.1, -1.1, 1.1]) { field in
      field.delays = [0.5, 0.5, 1.5]
      for (time, hides) in [(0.03, true), (0.55, false)] {
        DispatchQueue.main.asyncAfter(deadline: .now() + time) { field.hidesText = hides }
      }
    }
    XCTAssertEqual(result.wholePath.count, 4, "\(result)")
    XCTAssertEqual(result.path, result.wholePath, "\(result)")
    XCTAssertLessThan(result.waited, 1.65, "\(result)")
  }

  /// 앱이 지금 보여 주는 글보다 멀어도 이미 지나온 글 안으로 돌아가는 이동은 반드시 움직이므로 기다립니다.
  func testStopThenWaitsForMoveBackToKnownLine() {
    for kind in [Field.Kind.native, .web] {
      let field = Field("가나다라마바사\n아자차카타파하", cursor: 3, kind: kind)
      let finger = Finger(field)
      finger.point.y += line
      finger.mover.move(to: finger.point, at: 5)
      wait(0.4)
      let below = field.cursor
      XCTAssertGreaterThan(below, 7, "\(kind)")
      field.delays = [0.5]
      finger.point.y -= line * 0.7
      finger.mover.move(to: finger.point, at: 6)
      var cursors: [Int] = []
      finger.mover.stop { cursors.append(field.cursor) }
      wait(0.7)
      XCTAssertLessThan(field.cursor, 7, "\(kind)")
      XCTAssertEqual(cursors, [field.cursor], "\(kind) \(below) \(field.path)")
    }
  }

  /// 글의 끝에서 더 밀었다가 다른 줄로 돌아오면, 무시된 이동 때문에 더 기다리지 않습니다.
  func testStopThenContinuesAtOnceOnAnotherLineAfterTextEnd() {
    for kind in [Field.Kind.native, .web] {
      let field = Field("가나다라마바사\n아자차카타파하", cursor: 3, kind: kind)
      let finger = Finger(field)
      finger.point.y += line
      finger.mover.move(to: finger.point, at: 5)
      wait(0.6)
      finger.point.y += line
      finger.mover.move(to: finger.point, at: 6)
      wait(0.02)
      finger.point.y -= line * 1.7
      finger.mover.move(to: finger.point, at: 7)
      wait(0.2)
      XCTAssertLessThan(field.cursor, 7, "\(kind) \(field.path)")
      var isCalled = false
      finger.mover.stop { isCalled = true }
      XCTAssertTrue(isCalled, "\(kind) \(field.path)")
    }
  }

  /// 웹 입력창이 글의 끝을 넘는 이동을 끝에서 멈춰도, 그다음 이동까지 반영된 것으로 보지 않습니다. 0.3초가 지나 무시된 줄 알았던
  /// 이동이 늦게 반영돼도 마찬가지입니다.
  func testStopThenWaitsAfterMoveStopsAtTextEnd() {
    for (pause, delays) in [(0.12, [0.3, 0.9]), (0.35, [0.6, 0.6])] as [(TimeInterval, [TimeInterval])] {
      let field = Field("가나다라마바사", cursor: 3, kind: .web)
      field.delays = delays
      let finger = Finger(field)
      finger.point.y += line
      finger.mover.move(to: finger.point, at: 5)
      wait(pause)
      finger.point.x -= letter * 0.8
      finger.mover.move(to: finger.point, at: 6)
      var paths: [[Int]] = []
      finger.mover.stop { paths.append(field.path) }
      wait(1.1)
      XCTAssertEqual(field.path, [3, 7, 6], "\(pause)")
      XCTAssertEqual(paths, [field.path], "\(pause)")
    }
  }

  /// 앞뒤 글이 잠시 비었다가 그대로 돌아온 것은 이동이 반영된 것으로 세지 않습니다.
  func testStopThenDoesNotCountTextShownAgain() {
    let result = stopAfterMoves("가나다라마바사아자차카타파하", 3, [1.1, 1.1, 1.1, -1.1]) { field in
      field.delays = [0.5, 0.5, 1.4, 1.4]
      for (time, hides) in [(0.75, true), (0.9, false)] {
        DispatchQueue.main.asyncAfter(deadline: .now() + time) { field.hidesText = hides }
      }
    }
    XCTAssertEqual(result.wholePath, [3, 5, 7, 9, 7])
    XCTAssertEqual(result.path, result.wholePath, "\(result)")
    XCTAssertLessThan(result.waited, 1.55, "\(result)")
  }

  /// 글의 끝에 닿으면 남은 이동은 무시될 수 있어 2초까지 기다리지 않고, 끝에서 되돌아온 이동은 바로 확인합니다.
  func testStopThenDoesNotWaitLongAtTextEnd() {
    let pushed = stopAfterMoves("가나다라마바사", 3, [1.1, 1.1, 1.1]) { $0.delays = [0.3, 1, 1] }
    XCTAssertEqual(pushed.path, [3, 5, 7], "\(pushed)")
    XCTAssertLessThan(pushed.waited, 1.45, "\(pushed)")

    let returned = stopAfterMoves("가나다라마바사", 7, [1.1, -1.1], watching: 1) { $0.delay = 0.25 }
    XCTAssertEqual(returned.path, returned.wholePath, "\(returned)")
    XCTAssertEqual(returned.wholePath.count, 2, "\(returned)")
    XCTAssertLessThan(returned.waited, 0.4, "\(returned)")
  }

  /// 같은 쪽으로 보낸 이동이 한꺼번에 반영되면 시간 제한까지 기다리지 않습니다.
  func testStopThenContinuesAtOnceWhenMovesApplyTogether() {
    let result = stopAfterMoves("가나다라마바사", 0, [1.1, 1.1, 1.1]) {
      $0.delay = 0.4
      $0.appliesTogether = true
    }
    XCTAssertEqual(result.path, result.wholePath, "\(result)")
    XCTAssertEqual(result.wholePath.count, 4, "\(result)")
    XCTAssertLessThan(result.waited, 0.5, "\(result)")
  }

  /// 이동 사이가 0.3초보다 길어도 남은 이동을 기다리고, 이모지에서 글자를 세는 방식이 달라도 먼저 끝내지 않습니다.
  func testStopThenWaitsForSparseMovesAndEmoji() {
    let sparse = stopAfterMoves("가나다라마바사", 3, [1.1, -1.1, 1.1], every: 0.4) { $0.delay = 1 }
    XCTAssertEqual(sparse.path, sparse.wholePath, "\(sparse)")
    XCTAssertEqual(sparse.wholePath.count, 4, "\(sparse)")
    for kind in [Field.Kind.native, .web] {
      let emoji = stopAfterMoves("가👍나다라마", 1, [1.4, 1.1, 1.1], kind: kind) { $0.delay = 0.6 }
      XCTAssertEqual(emoji.path, emoji.wholePath, "\(kind) \(emoji)")
    }
  }

  /// 늦게 반영되는 이동을 기다리는 동안 끝내거나 입력창이 바뀌면 하지 않습니다.
  func testLateMoveDropsActionWhenCancelled() {
    let cancels: [(Finger) -> Void] = [{ $0.mover.stop() }, { $0.mover.reset() }, { $0.field.id = UUID() }]
    for (index, cancel) in cancels.enumerated() {
      for delay in [0.16, 0.45] {
        let (finger, cursors) = stopAfterMove(pause: 0.12) { $0.delay = delay }
        cancel(finger)
        wait(delay + 0.4)
        XCTAssertEqual(cursors(), [], "\(index) \(delay)")
        XCTAssertEqual(finger.field.cursor, 4)
      }
    }
  }

  /// 글의 끝이라 무시된 이동은 오래 기다리지 않고, 앱이 끝내 옮기지 않아도 멈춰 있지 않습니다.
  func testStopThenContinuesWhenMoveIsIgnored() {
    let end = finger("안녕하세요", 5)
    end.drag(letter * 3, settle: 0.4)
    var isCalled = false
    end.mover.stop { isCalled = true }
    XCTAssertTrue(isCalled, "무시된 지 오래된 이동은 기다리지 않습니다")

    let (ignored, cursors) = stopAfterMove(pause: 0.12) { $0.ignoresMoves = true }
    wait(1)
    XCTAssertEqual(cursors(), [])
    wait(1.2)
    XCTAssertEqual(cursors(), [5])
    XCTAssertEqual(ignored.field.path, [5])
  }

  // MARK: 속도

  /// 가만히 있다가 갑자기 밀어도 빠른 움직임으로 봅니다.
  func testFlickAfterHoldingMovesFast() {
    let text = String(repeating: "가", count: 40)
    func flick(_ first: TimeInterval) -> Int {
      var drag = CursorDrag(at: .zero, before: "", after: text, lineWidth: 353, fontSize: 17)
      drag.move(to: .zero, at: 1)
      drag.move(to: CGPoint(x: 30, y: 0), at: 1 + first)
      return drag.step(before: "", after: text)
    }
    XCTAssertEqual(flick(2), flick(1.0 / 60))
    XCTAssertGreaterThan(flick(2), 3)
  }

  /// 터치가 드문드문 와도 같은 손동작에는 같은 거리만큼 갑니다.
  func testLateTouchesDoNotMoveFarther() {
    let text = String(repeating: "가", count: 40)
    func distance(_ events: Int) -> Int {
      var drag = CursorDrag(at: .zero, before: "", after: text, lineWidth: 353, fontSize: 17)
      drag.move(to: .zero, at: 1)
      for event in 1...events {
        let part = Double(event) / Double(events)
        drag.move(to: CGPoint(x: 80 * part, y: 0), at: 1 + 0.2 * part)
      }
      return drag.step(before: "", after: text)
    }
    XCTAssertEqual(distance(24), distance(12))
    XCTAssertEqual(distance(24), distance(6))
  }

  func testFasterDragMovesFarther() {
    XCTAssertEqual(CursorDrag.gain(speed: 0), 1.04)
    XCTAssertEqual(CursorDrag.gain(speed: 300), 1.25, accuracy: 0.001)
    XCTAssertEqual(CursorDrag.gain(speed: 9000), 3.5)
    let gains = stride(from: 0.0, to: 6000, by: 50).map(CursorDrag.gain)
    XCTAssertEqual(gains, gains.sorted())
  }
}
