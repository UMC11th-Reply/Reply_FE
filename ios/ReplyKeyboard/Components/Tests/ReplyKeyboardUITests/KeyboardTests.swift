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
    check(KoreanKeys(width: 393), width: 393, height: 217)
    check(KoreanKeys(width: 702, compact: true), width: 702, height: 172)
    for notice in [nil, "AI 자동 변환은 준비 중이에요"] {
      check(
        MainToolbar(notice: notice, onGenerate: {}, onNotice: { _ in }), width: 320, height: 42)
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
          review: review, rating: 5, picking: false, tones: ReplyTone.allCases,
          notice: "리뷰를 먼저 복사해 주세요",
          onBack: {}, onPaste: {}, onRating: {}, onTone: { _ in })
        let size = UIHostingController(rootView: toolbar)
          .sizeThatFits(in: CGSize(width: width, height: 900))
        XCTAssertEqual(size.height, 87, accuracy: 1)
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
    compact: Bool = false, width: CGFloat = 393
  ) -> KeyLayout {
    KeyLayout(
      page: page, shifted: shifted, screen: .init(width: width, compact: compact, globe: globe))
  }

  /// 키의 크기와 간격은 iOS 27 기본 한국어 자판에서 쟀습니다. 첫 줄 위의 여백만 Figma를 따릅니다.
  func testKeysMatchSystemKeyboard() {
    func check(
      _ layout: KeyLayout, _ row: Int, y: CGFloat, height: CGFloat,
      _ edges: [Int: (CGFloat, CGFloat)],
      line: UInt = #line
    ) {
      for (key, (left, right)) in edges {
        let frame = layout.rows[row][key].frame
        XCTAssertEqual(frame.minX, left, accuracy: 0.5, line: line)
        XCTAssertEqual(frame.maxX, right, accuracy: 0.5, line: line)
        XCTAssertEqual(frame.minY, y, accuracy: 0.001, line: line)
        XCTAssertEqual(frame.height, height, line: line)
      }
    }
    // iPhone 15 Pro. 첫 줄은 기본 자판(576)과 같습니다. 기본 자판의 맨 아랫줄은 781까지 내려가지만 확장 화면은 777에서
    // 끝납니다. 모자란 4pt는 줄 간격(11 → 10.33)과 아랫줄 키(43 → 41)에서 절반씩 줄입니다.
    let regular = layout()
    XCTAssertEqual(regular.screen.height, 217)
    XCTAssertEqual(regular.rows[3].map(\.labelHeight), [43, 43, nil, 43])
    XCTAssertEqual(
      regular.rows[3][0].frame.maxY, regular.screen.height, accuracy: 0.001, "아랫줄이 확장 화면 안에 있습니다")
    check(regular, 0, y: 16, height: 43, [0: (6.7, 39.3), 9: (354, 386.7)])
    check(regular, 1, y: 69 + 1 / 3, height: 43, [0: (25.7, 58.3), 8: (334.7, 367.3)])
    check(
      regular, 2, y: 122 + 2 / 3, height: 43, [0: (6.7, 50.7), 1: (64.3, 97), 8: (342.3, 386.7)])
    check(
      regular, 3, y: 176, height: 41,
      [0: (6.7, 48.7), 1: (54.7, 97), 2: (103, 290), 3: (296, 386.7)])
    let number = layout(.number)
    check(number, 1, y: 69 + 1 / 3, height: 43, [0: (6.7, 39.3), 9: (354, 386.7)])
    check(number, 2, y: 122 + 2 / 3, height: 43, [1: (64.3, 112.3), 5: (280.7, 328.7)])
    // iPhone 18 Pro Max
    let large = layout(width: 440)
    check(large, 0, y: 16, height: 45, [0: (6.7, 43.7), 9: (396.3, 433.7)])
    check(large, 2, y: 128, height: 45, [0: (6.7, 56.7), 1: (71.3, 108.7), 8: (383.3, 433.7)])
    check(large, 3, y: 184, height: 45, [2: (114.7, 325.3)])
    // iPhone SE. 지구본이 자판 안에 있습니다.
    let small = layout(globe: true, width: 375)
    check(small, 2, y: 124, height: 42, [0: (6.5, 48.5), 1: (61.5, 92.5), 8: (326.5, 368.5)])
    check(
      small, 3, y: 178, height: 42,
      [0: (6.5, 46.5), 1: (52.5, 92.5), 2: (98.5, 129.5), 3: (135.5, 276.5), 4: (282.5, 368.5)])
    // 가로 방향의 iPhone 15 Pro와 SE
    let wide = layout(compact: true, width: 702)
    check(wide, 0, y: 18, height: 32, [0: (4, 68), 9: (634, 698)])
    check(wide, 2, y: 98, height: 32, [0: (4, 89), 1: (109, 173), 8: (613, 698)])
    check(wide, 3, y: 138, height: 32, [1: (74, 138), 2: (144, 558), 3: (564, 698)])
    let smallWide = layout(globe: true, compact: true, width: 667)
    check(smallWide, 0, y: 18, height: 32, [0: (72, 119), 9: (548, 595)])
    check(smallWide, 3, y: 138, height: 32, [2: (178, 214), 3: (220, 489), 4: (495, 595)])
  }

  /// Figma에서 툴바 버튼의 아래 끝과 첫 줄 사이는 17pt입니다. 툴바의 아래 여백 1pt를 뺀 나머지가 자판의 몫입니다.
  func testGapBelowToolbarMatchesDesign() {
    for page in [KeyboardPage.korean, .number, .symbol] {
      for (width, globe) in [(320, true), (375, true), (375, false), (390, false), (440, false)]
        as [(CGFloat, Bool)]
      {
        XCTAssertEqual(layout(page, globe: globe, width: width).rows[0][0].frame.minY + 1, 17)
      }
    }
  }

  func testPopup() throws {
    let keys = layout()
    func popup(_ layout: KeyLayout, _ row: Int, _ key: Int) -> CGRect {
      layout.popup(for: layout.rows[row][key].frame)
    }
    let middle = popup(keys, 1, 4)
    XCTAssertEqual(middle.width, 56.7, accuracy: 0.5)
    XCTAssertEqual(middle.height, 60.3, accuracy: 0.5)
    XCTAssertEqual(middle.midX, keys.rows[1][4].frame.midX, accuracy: 0.01)
    XCTAssertEqual(keys.rows[1][4].frame.minY - middle.maxY, 3.3, accuracy: 0.1)
    let wide = popup(layout(.number), 2, 1)
    XCTAssertEqual(wide.width, 72, accuracy: 0.5)
    XCTAssertEqual(wide.height, 65.5, accuracy: 0.5)

    // 양 끝에서는 화면 안쪽에 붙고, 첫 줄에서도 메인 툴바(42)를 더한 키보드 위로 잘리지 않습니다.
    for screen in [
      layout(), layout(width: 402), layout(width: 440), layout(globe: true, width: 375),
      layout(compact: true, width: 702), layout(globe: true, compact: true, width: 667),
    ] {
      for key in screen.rows[0].indices {
        let frame = popup(screen, 0, key)
        XCTAssertGreaterThanOrEqual(frame.minX, 0)
        XCTAssertLessThanOrEqual(frame.maxX, screen.screen.width)
        XCTAssertGreaterThanOrEqual(frame.minY, -42)
        // 높이를 줄여도 키와의 거리는 같고, 확대한 글자(37pt)가 들어갈 높이가 남습니다.
        XCTAssertEqual(screen.rows[0][key].frame.minY - frame.maxY, 3.33, accuracy: 0.01)
        XCTAssertGreaterThan(frame.height, 54)
      }
    }
    XCTAssertEqual(popup(keys, 0, 0).minX, 0)
    XCTAssertEqual(popup(keys, 0, 9).maxX, 393, accuracy: 0.01)
  }

  @MainActor
  func testPopupStaysBriefly() {
    let typing = Typing()
    typing.up(typing.down(.character("ㄱ")), .character("ㄱ"))
    XCTAssertEqual(typing.sent, [.character("ㄱ")], "보여 주는 동안 입력을 늦추지 않습니다")
    XCTAssertEqual(typing.view.shownKeys, [.character("ㄱ")])
    let next = typing.down(.character("ㅏ"))
    XCTAssertEqual(typing.view.shownKeys, [.character("ㅏ")])
    typing.up(next, .character("ㅏ"))
    RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.1))
    XCTAssertEqual(typing.view.shownKeys, [])

    typing.up(typing.down(.character("ㄴ")), .character("ㄴ"))
    typing.view.cancelPresses()
    XCTAssertEqual(typing.view.shownKeys, [])

    // 옆 키로 미끄러져 떼면 입력한 키를 보여 줍니다.
    typing.up(typing.down(.character("ㄱ")), .character("ㅅ"))
    XCTAssertEqual(typing.sent.last, .character("ㅅ"))
    XCTAssertEqual(typing.view.shownKeys, [.character("ㅅ")])
  }

  /// Shift를 누른 채 글자를 치다가 별점 창이 열려도 다음 글자가 쌍자음이 되지 않습니다.
  @MainActor
  func testCancelPressesReleasesHeldShift() {
    for types in [true, false] {
      let typing = Typing()
      let record = typing.view.onKey
      typing.view.onKey = { [view = typing.view] key, count in
        record(key, count)
        if key == .shift { view.shifted.toggle() }
      }
      let shift = typing.down(.shift)
      if types { typing.up(typing.down(.character("ㅂ")), .character("ㅂ")) }
      typing.view.cancelPresses()
      // 글자를 치지 않았으면 Shift를 한 번 누른 것과 같아 켜 둡니다.
      XCTAssertEqual(typing.view.shifted, !types)
      XCTAssertFalse(typing.view.holdsShift)
      typing.up(shift, .shift)
      XCTAssertEqual(typing.view.shifted, !types)
    }
  }

  func testPagesShareSpecialKeyPositions() {
    for (globe, compact, width) in [(false, false, 393), (true, false, 320), (false, true, 702)]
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
          XCTAssertGreaterThanOrEqual(row[0].frame.minX, 4)
          XCTAssertLessThanOrEqual(row.last?.frame.maxX ?? .infinity, width - 4 + 0.01)
          for (left, right) in zip(row, row.dropFirst()) {
            XCTAssertGreaterThanOrEqual(right.frame.minX - left.frame.maxX, 5.6)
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
    XCTAssertEqual(keys.key(at: CGPoint(x: 28, y: 63)), .character("ㅂ"))
    XCTAssertEqual(keys.key(at: CGPoint(x: 34, y: 66)), .character("ㅁ"))
    XCTAssertEqual(keys.key(at: CGPoint(x: 0, y: 85)), .character("ㅁ"))
    XCTAssertEqual(keys.key(at: CGPoint(x: 393, y: 9)), .character("ㅔ"))
    XCTAssertEqual(keys.key(at: CGPoint(x: 190, y: 216)), .space)
    // 툴바 버튼 바로 아래를 눌러도 첫 줄 글자가 들어가지 않습니다.
    XCTAssertNil(keys.key(at: CGPoint(x: 190, y: 7)))
    // 홈 버튼 기종의 가로 방향은 양옆이 비어 있습니다. iOS 기본 자판도 이 여백을 누르면 끝 키가 눌립니다.
    let wide = layout(globe: true, compact: true, width: 667)
    XCTAssertEqual(wide.key(at: CGPoint(x: 660, y: 114)), .delete)
    XCTAssertEqual(wide.key(at: CGPoint(x: 660, y: 34)), .character("ㅔ"))
  }

  /// 셋째 줄과 아랫줄 사이는 기본 자판에서 잰 비율로 나눕니다. 셋째 줄 키는 보이는 모양 전체를 지킵니다.
  func testTouchesAboveBottomRow() {
    for page in [KeyboardPage.korean, .number, .symbol] {
      for width: CGFloat in [375, 390, 393, 402, 413] {
        let keys = layout(page, width: width)
        let third = keys.rows[2]
        let gapTop = third[0].frame.maxY
        let bottomTop = keys.rows[3][0].frame.minY
        for item in third {
          for x in stride(from: item.frame.minX, through: item.frame.maxX, by: 1) {
            for y in stride(from: item.frame.minY, through: item.frame.maxY, by: 0.5) {
              XCTAssertEqual(keys.key(at: CGPoint(x: x, y: y)), item.id)
            }
          }
        }
        for item in keys.rows[3] {
          // 스페이스는 틈을 거의 다, 엔터는 아래쪽 3pt를 받고, 123과 이모지 위의 틈은 셋째 줄이 받습니다.
          let start = item.id == .space ? gapTop + 1 : item.id == .enter ? bottomTop - 3 : bottomTop
          for x in stride(from: item.frame.minX, through: item.frame.maxX, by: 1) {
            for y in stride(from: start + 0.1, through: keys.screen.height, by: 0.5) {
              XCTAssertEqual(keys.key(at: CGPoint(x: x, y: y)), item.id)
            }
            let above = keys.key(at: CGPoint(x: x, y: start - 0.1))
            XCTAssertTrue(third.contains { $0.id == above }, "\(item.id) 위")
          }
        }
      }
    }
  }

  /// 기본 자판과 줄 자리가 같은 기종은 줄 사이를 절반씩 나누는 원래 동작을 지킵니다.
  func testTouchesAboveBottomRowOnOtherScreens() {
    let screens = [
      layout(width: 440), layout(globe: true, width: 375), layout(compact: true, width: 734),
      layout(globe: true, compact: true, width: 667),
    ]
    for keys in screens {
      XCTAssertEqual(keys.screen.cut, 0)
      for item in keys.rows[3] {
        let middle = (keys.rows[2][0].frame.maxY + item.frame.minY) / 2
        let x = item.frame.midX
        XCTAssertEqual(keys.key(at: CGPoint(x: x, y: middle + 0.6)), item.id)
        let above = keys.key(at: CGPoint(x: x, y: middle - 0.6))
        XCTAssertTrue(keys.rows[2].contains { $0.id == above })
        XCTAssertEqual(keys.key(at: CGPoint(x: x, y: middle + 0.6), held: above), item.id)
      }
    }
  }

  /// 폭이 정해지기 전에도 크기가 음수인 키를 만들지 않습니다.
  func testNoNegativeSizesBeforeLayout() {
    for page in [KeyboardPage.korean, .number, .symbol, .emoji] {
      for (globe, compact) in [(false, false), (true, false), (false, true), (true, true)] {
        for item in layout(page, globe: globe, compact: compact, width: 0).rows.joined() {
          XCTAssertGreaterThanOrEqual(item.frame.size.width, 0)
        }
      }
    }
  }

  @MainActor
  func testKeyAccessibility() throws {
    let view = KeyboardKeysView(frame: CGRect(x: 0, y: 0, width: 390, height: 259))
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
    let view = KeyboardKeysView(frame: CGRect(x: 0, y: 0, width: 390, height: 259))
    private(set) var sent: [KeyboardKey] = []
    private(set) var repeats: [Int] = []
    private(set) var times: [TimeInterval] = []
    private let keys: [KeyLayout.Item]
    private let resizedAt: TimeInterval

    init(page: KeyboardPage = .korean, globe: Bool = false) {
      view.page = page
      view.showsGlobe = globe
      view.layoutIfNeeded()
      resizedAt = ProcessInfo.processInfo.systemUptime
      keys = KeyLayout(page: page, shifted: false, screen: .init(width: 390, globe: globe))
        .rows.flatMap { $0 }
      view.onKey = { [weak self] key, count in
        self?.sent.append(key)
        self?.repeats.append(count)
        self?.times.append(ProcessInfo.processInfo.systemUptime)
      }
    }

    func place(_ touch: FakeTouch, _ key: KeyboardKey, dy: CGFloat, after: TimeInterval) {
      let frame = keys.first { $0.id == key }?.frame ?? .zero
      touch.point = CGPoint(
        x: frame.midX, y: frame.midY + view.bounds.height - view.keysHeight + dy)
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

  /// 앞 손가락의 키가 한글 자판으로 돌려도, 숫자 자판에서 이미 누른 키는 그대로 입력합니다.
  @MainActor
  func testRolloverAfterPageChange() {
    for (first, second) in [
      (KeyboardKey.character("'"), KeyboardKey.character("1")), (.space, .character("1")),
      (.character("'"), .character("0")), (.character("'"), .character("?")),
    ] {
      let typing = Typing(page: .number)
      let send = typing.view.onKey
      typing.view.onKey = { [weak view = typing.view] key, count in
        send(key, count)
        if key == first { view?.page = .korean }
      }
      let firstTouch = typing.down(first)
      let secondTouch = typing.down(second)
      XCTAssertEqual(typing.view.page, .korean)
      typing.view.layoutIfNeeded()
      typing.up(firstTouch, first)
      typing.move(secondTouch, to: second, dy: 2)
      typing.up(secondTouch, second)
      XCTAssertEqual(typing.sent, [first, second])
    }
  }

  /// 지우는 동안 자판이 바뀌어도, 손가락이 지우기를 벗어나면 반복을 멈춥니다.
  @MainActor
  func testDeleteStopsAfterPageChange() {
    let typing = Typing()
    let touch = typing.down(.delete)
    typing.view.page = .number
    typing.view.layoutIfNeeded()
    typing.move(touch, to: .space)
    wait(0.7)
    XCTAssertEqual(typing.sent, [.delete])
    typing.up(touch, .space)
  }

  /// 자판을 바꾼 뒤 새로 그리기 전에 닿은 손가락은 뗄 때 새 자판의 키로 정합니다.
  @MainActor
  func testTouchBeforeNewPageIsDrawn() {
    let typing = Typing()
    typing.view.page = .number
    let touch = typing.down(.character("ㅂ"))
    typing.view.layoutIfNeeded()
    typing.up(touch, .character("ㅂ"))
    XCTAssertEqual(typing.sent, [.character("1")])
  }

  /// 누른 채 조금 밀린 손가락은 처음 누른 줄을 지키고, 확실히 옮기면 옮긴 키가 입력됩니다.
  @MainActor
  func testSlippingBetweenBottomRows() {
    func result(_ from: KeyboardKey, _ to: KeyboardKey, dy: CGFloat) -> [KeyboardKey] {
      let typing = Typing()
      let touch = typing.down(from)
      typing.move(touch, to: to, dy: dy)
      typing.up(touch, to, dy: dy)
      return typing.sent
    }
    // 셋째 줄 키의 가운데에서 아랫줄까지 31.8pt, 아랫줄 키의 가운데에서 셋째 줄까지 30.8pt입니다.
    for letter in "ㅊㅍㅠㅜ".map(KeyboardKey.character) {
      XCTAssertEqual(result(letter, letter, dy: 31), [letter])
      XCTAssertEqual(result(letter, letter, dy: 33), [.space])
      XCTAssertEqual(result(letter, .space, dy: 0), [.space])
    }
    XCTAssertEqual(result(.space, .space, dy: -20.5 - 16), [.space])
    XCTAssertEqual(result(.space, .space, dy: -40), [.space])
    XCTAssertEqual(result(.space, .character("ㅍ"), dy: 0), [.character("ㅍ")])
    // 삭제는 닿을 때 한 번 지우고, 엔터 쪽으로 밀려도 줄을 바꾸지 않습니다.
    XCTAssertEqual(result(.delete, .delete, dy: 31), [.delete])
    XCTAssertEqual(result(.shift, .shift, dy: 31), [.shift])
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

  /// 화면이 막 바뀌었을 때 누른 Shift도 떼기 전까지 쌍자음을 유지합니다.
  @MainActor
  func testHeldShiftAfterResize() {
    // 첫 글자를 Shift의 좌표가 정해지기 전이나 뒤에 칩니다.
    for early in [false, true] {
      let typing = Typing()
      let record = typing.view.onKey
      typing.view.onKey = { [view = typing.view] key, count in
        record(key, count)
        if key == .shift { view.shifted.toggle() } else if !view.holdsShift { view.shifted = false }
      }
      let shift = typing.down(.shift, after: 0.01)
      if early { typing.up(typing.down(.character("ㅂ")), .character("ㅂ")) }
      XCTAssertEqual(typing.sent, [])
      typing.move(shift, to: .shift)
      typing.view.layoutIfNeeded()
      for _ in 0..<(early ? 1 : 2) { typing.up(typing.down(.character("ㅂ")), .character("ㅂ")) }
      XCTAssertEqual(typing.sent, [.shift, .character("ㅃ"), .character("ㅃ")])
      typing.up(shift, .shift)
      XCTAssertFalse(typing.view.holdsShift)
      XCTAssertFalse(typing.view.shifted)
    }
  }

  /// 2배율 화면에서도 키의 위아래 끝이 물리 픽셀에 놓입니다.
  func testKeysOnPixels() {
    for scale: CGFloat in [2, 3] {
      let screen = KeyLayout.Screen(width: 393, scale: scale)
      for item in KeyLayout(page: .korean, shifted: false, screen: screen).rows.joined() {
        for edge in [item.frame.minX, item.frame.maxX, item.frame.minY, item.frame.maxY] {
          XCTAssertEqual(edge * scale, (edge * scale).rounded(), accuracy: 0.001)
        }
      }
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
  func testClicks() {
    let typing = Typing()
    var clicks = 0
    typing.view.onClick = { clicks += 1 }
    let first = typing.down(.character("ㄱ"))
    XCTAssertEqual(clicks, 1, "떼기 전, 닿을 때 소리가 납니다")
    let second = typing.down(.character("ㅏ"))
    typing.up(first, .character("ㄱ"))
    typing.up(second, .character("ㅏ"))
    XCTAssertEqual(clicks, 2)
    let delete = typing.down(.delete)
    wait(0.8)
    typing.up(delete, .delete)
    XCTAssertEqual(clicks - 2, typing.repeats.count - 2)
    XCTAssertGreaterThan(clicks, 4)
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
      let linear = [red, green, blue].map {
        $0 <= 0.03928 ? $0 / 12.92 : pow(($0 + 0.055) / 1.055, 2.4)
      }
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
        KoreanKeys(width: 358, pressed: [.character("ㅁ")])
      }.frame(width: 358).padding(16).background(Color(rgb: 0xDADADA)))
    renderer.scale = 2
    let image = try XCTUnwrap(renderer.uiImage)
    XCTAssertEqual(image.size.width, 390, accuracy: 1)
    let attachment = XCTAttachment(image: image)
    attachment.lifetime = .keepAlways
    add(attachment)
  }
}

extension KoreanKeys {
  fileprivate init(width: CGFloat, compact: Bool = false, pressed: Set<KeyboardKey> = []) {
    self.init(
      page: .korean, shifted: false,
      layout: KeyLayout(
        page: .korean, shifted: false, screen: .init(width: width, compact: compact)),
      pressed: pressed, category: .people)
  }
}
