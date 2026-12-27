import SwiftUI
import XCTest

@testable import KeyboardExamples
@testable import ReplyKeyboardUI

final class KeyboardTests: XCTestCase {
  @MainActor
  func testComponentSizes() {
    func check<V: View>(_ view: V, width: CGFloat, height: CGFloat, line: UInt = #line) {
      let controller = UIHostingController(rootView: view)
      let size = controller.sizeThatFits(in: CGSize(width: width, height: 900))
      XCTAssertEqual(size.height, height, accuracy: 1, line: line)
      XCTAssertLessThanOrEqual(size.width, width + 1, line: line)
    }
    check(KoreanKeys(), width: 320, height: 220)
    check(KoreanKeys(compact: true), width: 700, height: 160)
    for notice in [nil, "AI 정중 변환은 준비 중이에요"] {
      check(
        MainToolbar(notice: notice, onGenerate: {}, onNotice: { _ in }), width: 320, height: 54)
    }
    check(StarDropdown(rating: nil) { _ in }, width: 56, height: 243)
    check(StarDropdown(rating: nil, rowHeight: 28) { _ in }, width: 56, height: 203)
    check(ReviewPasteField(review: "") {}, width: 240, height: 36)
    check(StrategyCard("답글 내용") {}, width: 358, height: 47)
    check(StrategyCard("답글 내용", warning: "주의") {}, width: 358, height: 69)
    check(StrategyCard("답글 내용", showsNotice: true) {}, width: 358, height: 69)
    check(
      StrategyCard("맛있게 드셔 주셔서 감사해요! 단체 주문도 가능해요. 단체 주문은 하루 전에 전화로 말씀해 주세요.", showsNotice: true) {},
      width: 362, height: 92)
    check(SkeletonCard(), width: 358, height: 60)
    check(ConvertResultCard("바꾼 글") {}, width: 358, height: 56)
    check(ConvertResultCard("바꾼 글", scroll: true) {}, width: 320, height: 180)
    check(ReplyInput(text: .constant("")), width: 390, height: 60)
  }

  @MainActor
  func testReviewToolbarSize() {
    for width: CGFloat in [320, 390, 440] {
      for review in ["", String(repeating: "긴 리뷰 ", count: 200)] {
        let toolbar = ReviewToolbar(
          review: review, rating: 5, picking: false, notice: "리뷰를 먼저 복사해 주세요",
          onBack: {}, onPaste: {}, onRating: {}, onTone: { _ in })
        let size = UIHostingController(rootView: toolbar)
          .sizeThatFits(in: CGSize(width: width, height: 900))
        XCTAssertEqual(size.height, 99, accuracy: 1)
        XCTAssertLessThanOrEqual(size.width, width)
      }
    }
  }

  func testRatingDrag() {
    let dropdown = StarDropdown(rating: 2) { _ in }
    let centers: [CGFloat] = [28, 68, 108, 148, 188]
    XCTAssertEqual(centers.map { dropdown.rating(at: $0) }, [1, 2, 3, 4, 5])
    XCTAssertEqual(dropdown.rating(at: 0), 1)
    XCTAssertEqual(dropdown.rating(at: 209), 5)
    XCTAssertNil(dropdown.rating(at: 224))
    XCTAssertEqual(dropdown.rating(at: -20), 2)
    XCTAssertEqual(dropdown.rating(at: 300), 2)

    // 가로 방향에서 줄 높이를 줄여도 같은 칸이 골라져야 합니다.
    let compact = StarDropdown(rating: 2, rowHeight: 28) { _ in }
    XCTAssertEqual([24, 56, 88, 120, 152].map { compact.rating(at: $0) }, [1, 2, 3, 4, 5])
    XCTAssertNil(compact.rating(at: 180))
  }

  func testRows() {
    let korean = KeyLayout.characters(.korean, shifted: false)
    XCTAssertEqual(korean, ["ㅂㅈㄷㄱㅅㅛㅕㅑㅐㅔ", "ㅁㄴㅇㄹㅎㅗㅓㅏㅣ", "ㅋㅌㅊㅍㅠㅜㅡ"])
    XCTAssertEqual(KeyLayout.characters(.korean, shifted: true).first, "ㅃㅉㄸㄲㅆㅛㅕㅑㅒㅖ")
    XCTAssertEqual(
      KeyLayout.characters(.number, shifted: false), ["1234567890", "-/:;()₩&@\"", ".,?!'"])
    XCTAssertEqual(
      KeyLayout.characters(.symbol, shifted: false), ["[]{}#%^*+=", "_\\|~<>$£¥•", ".,?!'"])
  }

  private func layout(
    _ page: KeyboardPage = .korean, shifted: Bool = false, globe: Bool = false,
    compact: Bool = false, width: CGFloat = 370
  ) -> KeyLayout {
    KeyLayout(page: page, shifted: shifted, globe: globe, compact: compact, width: width)
  }

  /// Figma 109:15126의 위치와 크기입니다. Figma는 정수로 반올림되어 있어 1pt까지 허용합니다.
  func testKeysMatchFigma() {
    let rows = layout().rows
    func check(_ row: Int, _ key: Int, _ x: CGFloat, _ width: CGFloat, line: UInt = #line) {
      let frame = rows[row][key].frame
      XCTAssertEqual(frame.minX, x, accuracy: 1, line: line)
      XCTAssertEqual(frame.width, width, accuracy: 1.5, line: line)
      XCTAssertEqual(frame.minY, [8, 62, 116, 170][row], line: line)
      XCTAssertEqual(frame.height, 42, line: line)
    }
    check(0, 0, 3, 31)
    check(0, 9, 336, 31)
    check(1, 0, 22.5, 31)
    check(1, 8, 316.5, 31)
    check(2, 0, 3, 44)
    check(2, 1, 61, 30)
    check(2, 7, 278, 30)
    check(2, 8, 323, 44)
    check(3, 0, 3, 42)
    check(3, 1, 51, 43)
    check(3, 2, 100, 170)
    check(3, 3, 276, 91)
  }

  func testPagesShareSpecialKeyPositions() {
    for (globe, compact, width) in [(false, false, 370), (true, false, 300), (false, true, 730)]
      as [(Bool, Bool, CGFloat)]
    {
      let pages = [KeyboardPage.korean, .number, .symbol].map {
        layout($0, globe: globe, compact: compact, width: width).rows
      }
      for page in pages {
        XCTAssertEqual(page[3].map(\.frame), pages[0][3].map(\.frame))
        XCTAssertEqual(page[2].first?.frame, pages[0][2].first?.frame)
        XCTAssertEqual(page[2].last?.frame, pages[0][2].last?.frame)
        let keys = page.flatMap { $0 }
        XCTAssertEqual(Set(keys.map(\.id)).count, keys.count)
        for row in page {
          XCTAssertGreaterThanOrEqual(row[0].frame.minX, 3)
          XCTAssertLessThanOrEqual(row.last?.frame.maxX ?? .infinity, width - 3 + 0.01)
          for (left, right) in zip(row, row.dropFirst()) {
            XCTAssertGreaterThanOrEqual(right.frame.minX - left.frame.maxX, 5.99)
          }
        }
      }
    }
  }

  func testTouchesBetweenKeys() {
    let keys = layout()
    for row in keys.rows {
      for (left, right) in zip(row, row.dropFirst()) {
        let gap = right.frame.minX - left.frame.maxX
        let y = left.frame.midY
        XCTAssertEqual(keys.key(at: CGPoint(x: left.frame.maxX + gap * 0.4, y: y)), left.id)
        XCTAssertEqual(keys.key(at: CGPoint(x: left.frame.maxX + gap * 0.6, y: y)), right.id)
      }
    }
    // 줄 사이, 가장자리, 자판 바깥
    XCTAssertEqual(keys.key(at: CGPoint(x: 18, y: 55)), .character("ㅂ"))
    XCTAssertEqual(keys.key(at: CGPoint(x: 24, y: 57)), .character("ㅁ"))
    XCTAssertEqual(keys.key(at: CGPoint(x: -8, y: 80)), .character("ㅁ"))
    XCTAssertEqual(keys.key(at: CGPoint(x: 380, y: 0)), .character("ㅔ"))
    XCTAssertEqual(keys.key(at: CGPoint(x: 180, y: 219)), .space)
    XCTAssertNil(keys.key(at: CGPoint(x: 180, y: -1)))
  }

  @MainActor
  func testKeyAccessibility() throws {
    let view = KeyboardKeysView(frame: CGRect(x: 0, y: 0, width: 390, height: 274))
    var sent: [KeyboardKey] = []
    view.onKey = { key, _ in sent.append(key) }
    view.shifted = true
    view.layoutIfNeeded()
    let elements = try XCTUnwrap(view.accessibilityElements as? [UIAccessibilityElement])
    XCTAssertEqual(elements.count, 32)
    XCTAssertEqual(elements.first?.accessibilityLabel, "ㅃ")
    let shift = try XCTUnwrap(elements.first { $0.accessibilityLabel == "쌍자음" })
    XCTAssertTrue(shift.accessibilityTraits.contains(.selected))
    XCTAssertTrue(shift.accessibilityActivate())
    XCTAssertEqual(sent, [.shift])

    view.showsGlobe = true
    view.layoutIfNeeded()
    XCTAssertEqual(view.accessibilityElements?.contains { $0 as? UIButton === view.globe }, true)
  }

  private final class FakeTouch: UITouch {
    var point = CGPoint.zero
    var time: TimeInterval = 0
    override var timestamp: TimeInterval { time }
    override func location(in view: UIView?) -> CGPoint { point }
  }

  /// 메인 화면 크기의 자판에 손가락을 대고 움직입니다. `after`는 화면 크기가 바뀐 뒤 지난 시간입니다.
  @MainActor
  private final class Typing {
    let view = KeyboardKeysView(frame: CGRect(x: 0, y: 0, width: 390, height: 274))
    private(set) var sent: [KeyboardKey] = []
    private(set) var repeats: [Int] = []
    private(set) var times: [TimeInterval] = []
    private let keys: [KeyLayout.Item]
    private let resizedAt: TimeInterval

    init(globe: Bool = false) {
      view.showsGlobe = globe
      view.layoutIfNeeded()
      resizedAt = ProcessInfo.processInfo.systemUptime
      keys = KeyLayout(page: .korean, shifted: false, globe: globe, compact: false, width: 370)
        .rows.flatMap { $0 }
      view.onKey = { [weak self] key, count in
        self?.sent.append(key)
        self?.repeats.append(count)
        self?.times.append(ProcessInfo.processInfo.systemUptime)
      }
    }

    func place(_ touch: FakeTouch, _ key: KeyboardKey, dy: CGFloat, after: TimeInterval) {
      let frame = keys.first { $0.id == key }?.frame ?? .zero
      touch.point = CGPoint(x: frame.midX + 10, y: frame.midY + 54 + dy)
      touch.time = resizedAt + after
    }

    func down(_ key: KeyboardKey, dy: CGFloat = 0, after: TimeInterval = 1) -> FakeTouch {
      let touch = FakeTouch()
      place(touch, key, dy: dy, after: after)
      view.touchesBegan([touch], with: nil)
      return touch
    }

    func move(_ touch: FakeTouch, to key: KeyboardKey, dy: CGFloat = 0, after: TimeInterval = 1) {
      place(touch, key, dy: dy, after: after)
      view.touchesMoved([touch], with: nil)
    }

    func up(_ touch: FakeTouch, _ key: KeyboardKey, dy: CGFloat = 0, after: TimeInterval = 1) {
      place(touch, key, dy: dy, after: after)
      view.touchesEnded([touch], with: nil)
    }
  }

  @MainActor
  func testRollover() {
    let typing = Typing()
    let first = typing.down(.character("ㄱ"))
    let second = typing.down(.character("ㅏ"))
    XCTAssertEqual(typing.sent, [.character("ㄱ")])
    typing.up(first, .character("ㄱ"))
    typing.up(second, .character("ㅏ"))
    XCTAssertEqual(typing.sent, [.character("ㄱ"), .character("ㅏ")])

    let shift = typing.down(.shift)
    typing.up(typing.down(.character("ㅂ")), .character("ㅂ"))
    XCTAssertTrue(typing.view.holdsShift)
    typing.up(shift, .shift)
    XCTAssertEqual(typing.sent.suffix(2), [.shift, .character("ㅂ")])
  }

  // "께서"를 빠르게 치면 앞 글자를 떼기 전에 다음 글자가 닿습니다.
  @MainActor
  func testRolloverAfterShift() {
    for holding in [false, true] {
      let typing = Typing()
      let record = typing.view.onKey
      // 컨트롤러처럼 Shift를 누르고 있지 않으면 한 글자 뒤에 풉니다.
      typing.view.onKey = { [view = typing.view] key, count in
        record(key, count)
        if key == .shift { view.shifted.toggle() } else if !view.holdsShift { view.shifted = false }
      }
      let shift = typing.down(.shift)
      if !holding { typing.up(shift, .shift) }
      typing.view.layoutIfNeeded()

      let letters = "ㄱㅔㅅ".map(KeyboardKey.character)
      let touches = letters.map { typing.down($0) }
      for (touch, letter) in zip(touches, letters) { typing.up(touch, letter) }
      if holding { typing.up(shift, .shift) }

      let expected = (holding ? "ㄲㅖㅆ" : "ㄲㅔㅅ").map(KeyboardKey.character)
      XCTAssertEqual(typing.sent, [.shift] + expected + (holding ? [.shift] : []))
      XCTAssertFalse(typing.view.shifted)
    }
  }

  // 화면이 바뀐 직후에 닿은 손가락은 좌표가 45pt 어긋날 수 있습니다.
  @MainActor
  func testKeyWaitsForSettledPosition() {
    for lifted in [true, false] {
      let typing = Typing()
      let first = typing.down(.character("ㄱ"), dy: 45, after: 0.01)
      let second = typing.down(.character("ㅏ"))
      XCTAssertEqual(typing.sent, [])
      if lifted { typing.up(second, .character("ㅏ")) }
      typing.up(first, .character("ㄱ"))
      if !lifted { typing.up(second, .character("ㅏ")) }
      XCTAssertEqual(typing.sent, [.character("ㄱ"), .character("ㅏ")])
    }

    // 움직이면 그때 좌표로 정하므로 더 기다리지 않습니다.
    let typing = Typing()
    let first = typing.down(.character("ㄱ"), dy: 45, after: 0.01)
    typing.move(first, to: .character("ㄱ"))
    let delete = typing.down(.delete)
    XCTAssertEqual(typing.sent, [.character("ㄱ"), .delete])
    typing.up(delete, .delete)
    typing.up(first, .character("ㄱ"))
    XCTAssertEqual(typing.sent, [.character("ㄱ"), .delete])

    // 앞 손가락의 키가 정해지기 전에는 바로 동작하는 키도 순서를 지킵니다.
    let waiting = Typing()
    let letter = waiting.down(.character("ㄱ"), dy: 45, after: 0.01)
    waiting.up(waiting.down(.number), .number)
    XCTAssertEqual(waiting.sent, [])
    waiting.up(letter, .character("ㄱ"))
    XCTAssertEqual(waiting.sent, [.character("ㄱ"), .number])
  }

  @MainActor
  func testCancelledTouchReleasesWaitingKey() {
    let typing = Typing()
    let first = typing.down(.character("ㄱ"), dy: 45, after: 0.01)
    typing.up(typing.down(.character("ㅏ")), .character("ㅏ"))
    typing.view.touchesCancelled([first], with: nil)
    XCTAssertEqual(typing.sent, [.character("ㅏ")])
  }

  // iOS 27 기본 자판에서 끌어서 뗀 결과와 같습니다.
  @MainActor
  func testDraggingBetweenKeys() {
    func drag(_ from: KeyboardKey, _ to: KeyboardKey, dy: CGFloat = 0) -> [KeyboardKey] {
      let typing = Typing(globe: true)
      let touch = typing.down(from)
      typing.move(touch, to: to, dy: dy)
      typing.up(touch, to, dy: dy)
      return typing.sent
    }
    let letter = KeyboardKey.character("ㅏ")
    XCTAssertEqual(drag(letter, .character("ㅓ")), [.character("ㅓ")])
    XCTAssertEqual(drag(letter, .space), [.space])
    for key in [KeyboardKey.delete, .shift, .enter, .number, .emoji, .nextKeyboard] {
      XCTAssertEqual(drag(letter, key), [letter])
    }
    XCTAssertEqual(drag(letter, .enter, dy: 60), [letter])
    XCTAssertEqual(drag(letter, .space, dy: 60), [.space])
    XCTAssertEqual(drag(letter, .character("ㅑ"), dy: -60), [])
    XCTAssertEqual(drag(.enter, letter), [letter])
    XCTAssertEqual(drag(.space, .enter), [.space])
    XCTAssertEqual(drag(.enter, .enter), [.enter])
  }

  /// 누르는 동안 `seconds`가 지나게 합니다.
  private func wait(_ seconds: TimeInterval) {
    RunLoop.main.run(until: Date(timeIntervalSinceNow: seconds))
  }

  @MainActor
  func testDeleteRepeatsUntilReleased() {
    let typing = Typing()
    let touch = typing.down(.delete)
    XCTAssertEqual(typing.repeats, [0])
    wait(0.3)
    XCTAssertEqual(typing.repeats, [0])
    wait(0.35)
    XCTAssertEqual(Array(typing.repeats.prefix(2)), [0, 1])
    typing.up(touch, .delete)
    let count = typing.repeats.count
    wait(0.6)
    XCTAssertEqual(typing.repeats.count, count)

    // 짧게 여러 번 누르면 누른 만큼만 지웁니다.
    let tapping = Typing()
    for _ in 0..<8 { tapping.up(tapping.down(.delete), .delete) }
    wait(0.6)
    XCTAssertEqual(tapping.repeats, Array(repeating: 0, count: 8))
  }

  @MainActor
  func testDeleteStartsRepeatingAfterPositionSettles() {
    let typing = Typing()
    let touch = typing.down(.delete, after: 0.01)
    typing.move(touch, to: .delete, after: 0.02)
    wait(0.55)
    XCTAssertEqual(typing.sent, [])

    typing.move(touch, to: .delete)
    XCTAssertEqual(typing.repeats, [0])
    wait(0.6)
    XCTAssertEqual(Array(typing.repeats.prefix(2)), [0, 1])
    typing.up(touch, .delete)
    let count = typing.repeats.count
    wait(0.6)
    XCTAssertEqual(typing.repeats.count, count)
  }

  @MainActor
  func testWaitingDeleteRepeatsAfterEarlierTouchSettles() {
    let settle: [(Typing, FakeTouch) -> Void] = [
      { typing, touch in typing.move(touch, to: .character("ㄱ")) },
      { typing, touch in typing.up(touch, .character("ㄱ")) },
      { typing, touch in typing.view.touchesCancelled([touch], with: nil) },
    ]
    for (index, settle) in settle.enumerated() {
      let typing = Typing()
      let letter = typing.down(.character("ㄱ"), dy: 45, after: 0.01)
      let delete = typing.down(.delete)
      XCTAssertEqual(typing.sent, [])
      settle(typing, letter)
      XCTAssertEqual(typing.sent, index == 2 ? [.delete] : [.character("ㄱ"), .delete])
      wait(0.6)
      XCTAssertTrue(typing.repeats.contains(1))
      typing.up(delete, .delete)
      let count = typing.repeats.count
      wait(0.6)
      XCTAssertEqual(typing.repeats.count, count)
      typing.view.cancelPresses()
    }

    // 기다리는 동안 이미 뗀 삭제는 한 번만 실행하고 반복을 예약하지 않습니다.
    let typing = Typing()
    let letter = typing.down(.character("ㄱ"), dy: 45, after: 0.01)
    typing.up(typing.down(.delete), .delete)
    typing.up(letter, .character("ㄱ"))
    wait(0.6)
    XCTAssertEqual(typing.sent, [.character("ㄱ"), .delete])
    XCTAssertEqual(typing.repeats, [0, 0])
  }

  @MainActor
  func testSecondDeleteDoesNotResetRepeatProgress() {
    let typing = Typing()
    let first = typing.down(.delete)
    wait(0.6)
    let lastRepeat = typing.repeats.last ?? 0
    XCTAssertGreaterThan(lastRepeat, 0)

    let second = typing.down(.delete)
    XCTAssertEqual(typing.repeats.last, 0)
    wait(0.25)
    XCTAssertGreaterThan(typing.repeats.last ?? 0, lastRepeat)
    XCTAssertTrue(
      typing.repeats.filter { $0 > 0 }.enumerated().allSatisfy { $0.element == $0.offset + 1 })
    typing.up(second, .delete)
    typing.up(first, .delete)
    let count = typing.repeats.count
    wait(0.6)
    XCTAssertEqual(typing.repeats.count, count)
  }

  @MainActor
  func testDeleteRepeatsUntilLastActiveTouchStops() {
    let stops: [(Typing, FakeTouch) -> Void] = [
      { typing, touch in typing.up(touch, .delete) },
      { typing, touch in typing.view.touchesCancelled([touch], with: nil) },
      { typing, touch in
        typing.move(touch, to: .character("ㅡ"))
        typing.move(touch, to: .character("ㅜ"))
        typing.up(touch, .character("ㅜ"))
      },
    ]
    for stopsFirst in [false, true] {
      for stop in stops {
        let typing = Typing()
        let first = typing.down(.delete)
        let second = typing.down(.delete)
        wait(0.6)
        stop(typing, stopsFirst ? first : second)
        let count = typing.repeats.count
        wait(0.25)
        XCTAssertGreaterThan(typing.repeats.count, count)
        typing.up(stopsFirst ? second : first, .delete)
        let finalCount = typing.repeats.count
        wait(0.6)
        XCTAssertEqual(typing.repeats.count, finalCount)
      }
    }
  }

  @MainActor
  func testDeleteDoesNotResumeAfterLeavingKey() {
    let typing = Typing()
    let touch = typing.down(.delete)
    typing.move(touch, to: .character("ㅡ"))
    typing.move(touch, to: .delete)
    wait(0.6)
    XCTAssertEqual(typing.repeats, [0])
    typing.up(touch, .delete)
    wait(0.6)
    XCTAssertEqual(typing.repeats, [0])
  }

  @MainActor
  func testCancelPressesDuringDeleteCallbackDoesNotLeaveTimer() {
    for cancelAt in [0, 1] {
      let typing = Typing()
      let record = typing.view.onKey
      typing.view.onKey = { [view = typing.view] key, count in
        record(key, count)
        if count == cancelAt { view.cancelPresses() }
      }
      let touch = typing.down(.delete)
      wait(0.8)
      XCTAssertEqual(typing.repeats, Array(0...cancelAt))
      typing.up(touch, .delete)
      typing.view.onKey = record

      // 취소한 뒤 새 삭제는 처음부터 정상적으로 반복합니다.
      let next = typing.down(.delete)
      wait(0.6)
      XCTAssertEqual(Array(typing.repeats.dropFirst(cancelAt + 1).prefix(2)), [0, 1])
      typing.up(next, .delete)
      let count = typing.repeats.count
      wait(0.6)
      XCTAssertEqual(typing.repeats.count, count)
    }
  }

  @MainActor
  func testDeleteStopsWhenInterrupted() {
    let stops: [(Typing, FakeTouch) -> Void] = [
      { typing, touch in typing.view.touchesCancelled([touch], with: nil) },
      { typing, touch in typing.move(touch, to: .character("ㅡ")) },
      { typing, _ in typing.view.cancelPresses() },
    ]
    for stop in stops {
      let typing = Typing()
      stop(typing, typing.down(.delete))
      wait(0.6)
      XCTAssertEqual(typing.sent, [.delete])
    }

    // 글자를 누른 채 삭제로 옮겨 멈춰 있어도 지우지 않습니다.
    let typing = Typing()
    let touch = typing.down(.character("ㅡ"))
    typing.move(touch, to: .delete)
    wait(0.6)
    typing.up(touch, .delete)
    XCTAssertEqual(typing.sent, [.character("ㅡ")])
  }

  /// 한 글자씩 스무 번 반복한 뒤에는 간격이 0.1초에서 0.35초로 늘어납니다.
  @MainActor
  func testDeleteSlowsDownForWords() throws {
    let typing = Typing()
    let touch = typing.down(.delete)
    wait(3.2)
    typing.up(touch, .delete)
    let first = try XCTUnwrap(typing.repeats.firstIndex(of: KeyboardKeysView.characterRepeats + 1))
    XCTAssertGreaterThan(typing.repeats.count, first + 1)
    XCTAssertLessThan(typing.times[first] - typing.times[first - 1], 0.3)
    XCTAssertGreaterThan(typing.times[first + 1] - typing.times[first], 0.34)
  }

  @MainActor
  func testGlobeWhileResizing() {
    let typing = Typing(globe: true)
    typing.up(typing.down(.nextKeyboard, dy: -45, after: 0.01), .nextKeyboard)
    XCTAssertEqual(typing.sent, [.nextKeyboard])
  }

  func testDarkTextContrast() {
    func brightness(_ color: Color) -> CGFloat {
      var (red, green, blue): (CGFloat, CGFloat, CGFloat) = (0, 0, 0)
      UIColor(color).resolvedColor(with: UITraitCollection(userInterfaceStyle: .dark))
        .getRed(&red, green: &green, blue: &blue, alpha: nil)
      let linear = [red, green, blue].map { $0 <= 0.03928 ? $0 / 12.92 : pow(($0 + 0.055) / 1.055, 2.4) }
      return 0.2126 * linear[0] + 0.7152 * linear[1] + 0.0722 * linear[2]
    }
    func contrast(_ front: Color, _ back: Color) -> CGFloat {
      (brightness(front) + 0.05) / (brightness(back) + 0.05)
    }
    // 반투명한 버튼이 밝은 앱 위에서 가장 밝아졌을 때의 색입니다.
    let button = Color(rgb: 0x565656)
    for text in [Color.hint, .secondaryInk] { XCTAssertGreaterThan(contrast(text, button), 4.5) }
    XCTAssertGreaterThan(contrast(.secondaryInk, .dropdown), 4.5)
    XCTAssertGreaterThan(contrast(.emptyStar, .dropdown), 3)
  }

  @MainActor
  func testHostReviewBodyRemainsVisibleInDarkMode() throws {
    guard #available(iOS 16, *) else {
      throw XCTSkip("이미지 렌더링 테스트는 iOS 16 이상에서 실행합니다.")
    }
    for scheme in [ColorScheme.light, .dark] {
      func render(_ text: String) throws -> UIImage {
        var image: UIImage?
        UITraitCollection(userInterfaceStyle: scheme == .dark ? .dark : .light).performAsCurrent {
          let renderer = ImageRenderer(
            content: HostReview(text: text, showPhotos: false)
              .frame(width: 320).environment(\.colorScheme, scheme))
          renderer.scale = 1
          image = renderer.uiImage
        }
        return try XCTUnwrap(image)
      }
      let image = try render("리뷰 본문 확인")
      let blank = try render("        ")
      XCTAssertEqual(image.size, blank.size)
      let pixels = try XCTUnwrap(image.cgImage?.dataProvider?.data) as Data
      let blankPixels = try XCTUnwrap(blank.cgImage?.dataProvider?.data) as Data
      // 본문만 공백으로 바꾼 이미지와 비교해 흰 배경 위에 실제 글자가 그려졌는지 확인합니다.
      XCTAssertGreaterThan(zip(pixels, blankPixels).filter { $0 != $1 }.count, 100, "\(scheme)")
      let attachment = XCTAttachment(image: image)
      attachment.name = "HostReview-\(scheme)"
      attachment.lifetime = .keepAlways
      add(attachment)
    }
  }

  @MainActor
  func testAssets() {
    XCTAssertTrue(KeyboardType.font(14, 500).familyName.contains("Pretendard"))
    for icon in KeyboardIcon.allCases {
      XCTAssertNotNil(
        UIImage(named: icon.rawValue, in: KeyboardIcon.bundle, compatibleWith: nil), icon.rawValue)
    }
  }

  @MainActor
  func testStaticPreview() throws {
    guard #available(iOS 16, *) else {
      throw XCTSkip("이미지 렌더링 테스트는 iOS 16 이상에서 실행합니다.")
    }
    let renderer = ImageRenderer(
      content: VStack(spacing: 12) {
        HostNavigation {}
        ReviewPasteField(review: "") {}
        HStack {
          ToolbarIconButton(.generate, label: "생성", selected: true) {}
          ToolbarIconButton(.polish, label: "변환") {}
          ToolbarIconButton(.phrases, label: "문구") {}.disabled(true)
          ToolbarIconButton(.refresh, label: "새로고침") {}
          ToolbarIconButton(.add, label: "추가") {}
          StarButton(rating: 5) {}
        }
        HStack {
          CategoryTab("칭찬", selected: true) {}
          CategoryTab("문의") {}
          CategoryTab("품절") {}.disabled(true)
        }
        HStack {
          StarDropdown(rating: 3) { _ in }
          VStack(spacing: 8) {
            HStack {
              ContextTag("불만", danger: true)
              ContextTag("배달")
              UnderlinedLink {}
            }
            GeneratingIndicator()
            SkeletonCard()
            StrategyCard("답글 내용", warning: "보상 약속 표현이 있어요") {}
          }
        }
        PhraseCard("기본 문구") {}
        ConversionStatus(.loading)
        ConversionStatus(.done("변환된 문장"))
        ConversionStatus(.complete)
        ConvertResultCard("바꾼 글") {}
        KoreanKeys(pressed: [.character("ㅁ")]).frame(width: 370)
      }.frame(width: 358).padding(16).background(Color(rgb: 0xDADADA)))
    renderer.scale = 2
    let image = try XCTUnwrap(renderer.uiImage)
    XCTAssertEqual(image.size.width, 390, accuracy: 1)
    let attachment = XCTAttachment(image: image)
    attachment.lifetime = .keepAlways
    add(attachment)
  }
}
