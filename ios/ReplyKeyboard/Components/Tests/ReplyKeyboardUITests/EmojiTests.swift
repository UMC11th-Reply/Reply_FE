import SwiftUI
import XCTest

@testable import ReplyKeyboardUI

final class EmojiTests: XCTestCase {
  func testSections() {
    let sections = EmojiList.sections
    XCTAssertEqual(sections.count, EmojiCategory.allCases.count)
    // 분홍 하트는 iOS 17부터 있습니다.
    let first: Character = EmojiList.isSupported("🩷") ? "🩷" : "❤️"
    XCTAssertEqual(sections.map { $0.first }, ["😀", "🐶", "🍏", "⚽", "🚗", "⌚", first, "🏳️"])
    XCTAssertTrue(sections.allSatisfy { $0.count > 80 })
    let all = sections.flatMap { $0 }
    XCTAssertEqual(Set(all).count, all.count)
    XCTAssertTrue(all.contains("🇰🇷"))
    XCTAssertTrue(all.contains("👨‍👩‍👧‍👦"))
    // 이름이 비면 VoiceOver가 카테고리를 읽지 못하고, 아이콘 이름이 틀리면 빈 칸이 됩니다.
    for category in EmojiCategory.allCases {
      XCTAssertFalse(category.name.isEmpty)
      XCTAssertTrue((category.symbol == nil) != (category.drawing == nil))
      if let symbol = category.symbol {
        XCTAssertNotNil(UIImage(systemName: symbol), symbol)
      }
    }
  }

  /// 분류와 순서는 iOS 27 기본 이모지 자판에서 읽은 것입니다.
  func testOrderMatchesSystemKeyboard() {
    func check(_ category: EmojiCategory, _ expected: String) {
      let supported = expected.filter(EmojiList.isSupported)
      XCTAssertEqual(
        String(EmojiList.sections[category.rawValue].prefix(supported.count)), supported)
    }
    check(.people, "😀😃😄😁😆🥹😅😂🤣🥲☺️😊😇🙂🙃😉😌😍🥰😘😗😙😚😋😛😝😜🤪")
    check(.activity, "⚽🏀🏈⚾🥎🎾🏐🏉🥏🎱")
    check(.symbols, "🩷❤️🧡💛💚🩵💙💜🖤🩶🤍🤎💔")
    // 유니코드의 분류와 다른 이모지입니다.
    let moved: [(EmojiCategory, [Character])] = [
      (.nature, ["🙈", "🎄"]), (.activity, ["🏂", "🛹", "🏹"]), (.travel, ["🦽", "🎇"]),
      (.objects, ["⏰", "🕹️", "🎈"]), (.symbols, ["❤️", "💯"]),
    ]
    for (category, emoji) in moved {
      for item in emoji {
        XCTAssertTrue(EmojiList.sections[category.rawValue].contains(item), "\(item)")
      }
    }
  }

  func testNewEmojiAreFiltered() {
    let text = "😀 +🫠\n🇰🇷 +🫩 ab\n"
    XCTAssertEqual(EmojiList.parse(text) { _ in true }, [["😀", "🫠"], ["🇰🇷", "🫩"]])
    XCTAssertEqual(EmojiList.parse(text) { $0 != "🫩" }, [["😀", "🫠"], ["🇰🇷"]])
    // 원래 있던 이모지는 확인하지 않고 그대로 씁니다.
    XCTAssertEqual(EmojiList.parse(text) { _ in false }, [["😀"], ["🇰🇷"]])
  }

  func testUnsupportedEmojiAreDetected() {
    for emoji: Character in ["☺️", "#️⃣", "🇰🇷", "👨‍👩‍👧‍👦", "👩‍❤️‍💋‍👨", "🏴󠁧󠁢󠁥󠁮󠁧󠁿"] {
      XCTAssertTrue(EmojiList.isSupported(emoji), "\(emoji)")
    }
    // 배정되지 않은 문자, 없는 국기, 없는 결합은 네모나 여러 개로 그려집니다.
    for emoji: Character in ["\u{1FAFF}", "🇽🇽", "🐶\u{200D}🚗", "a"] {
      XCTAssertFalse(EmojiList.isSupported(emoji), "\(emoji)")
    }
    for emoji in EmojiList.sections.flatMap({ $0 }) {
      XCTAssertTrue(EmojiList.isSupported(emoji), "\(emoji)")
    }
  }

  private let layouts: [(globe: Bool, compact: Bool, width: CGFloat)] = [
    (false, false, 390), (true, false, 320), (true, false, 375), (false, true, 702),
  ]

  func testPanelBar() {
    for (globe, compact, width) in layouts {
      let layout = KeyLayout(
        page: .emoji, shifted: false, screen: .init(width: width, compact: compact, globe: globe))
      let bar = layout.rows[0]
      XCTAssertEqual(bar.first?.id, .korean)
      XCTAssertEqual(bar.last?.id, .delete)
      XCTAssertEqual(bar.contains { $0.id == .nextKeyboard }, globe)
      XCTAssertEqual(bar.count, EmojiCategory.allCases.count + (globe ? 3 : 2))
      // 순서대로 겹치지 않게, 고른 간격으로 놓입니다.
      for (left, right) in zip(bar, bar.dropFirst()) {
        XCTAssertGreaterThanOrEqual(right.frame.minX - left.frame.maxX, -0.01)
      }
      let middle = bar.dropFirst().dropLast().map(\.frame.midX)
      let steps = zip(middle, middle.dropFirst()).map { $1 - $0 }
      XCTAssertEqual(steps.max() ?? 0, steps.min() ?? 1, accuracy: 0.01)
      // 줄이 자판 안에 있어 한글 자판과 오갈 때 높이가 바뀌지 않습니다.
      XCTAssertGreaterThanOrEqual(bar[0].frame.minX, 0)
      XCTAssertLessThanOrEqual(bar.last?.frame.maxX ?? .infinity, width)
      XCTAssertLessThanOrEqual(bar[0].frame.maxY, layout.screen.height)
    }
  }

  /// iPhone 15 Pro(폭 393)의 iOS 기본 이모지 자판에서 잰 자리입니다.
  func testPanelMatchesSystemKeyboard() throws {
    let bar = KeyLayout(page: .emoji, shifted: false, screen: .init(width: 393)).rows[0]
    let centers = bar.map(\.frame.midX)
    XCTAssertEqual(centers[0], 27, accuracy: 1)
    XCTAssertEqual(centers[1], 65.4, accuracy: 1)
    XCTAssertEqual(centers[8], 327.6, accuracy: 1)
    XCTAssertEqual(centers[9], 368.7, accuracy: 1)
  }

  @MainActor
  func testGridMatchesSystemKeyboard() throws {
    for (width, columns) in [(CGFloat(375), 7), (393, 7), (440, 8)] {
      let grid = EmojiGridView()
      grid.frame = CGRect(x: 0, y: 0, width: width, height: 194)
      grid.layoutIfNeeded()
      let frames = (0..<(columns * 4)).compactMap {
        grid.layoutAttributesForItem(at: IndexPath(item: $0, section: 0))?.frame
      }
      XCTAssertEqual(frames[0].midX, 34.6, accuracy: 0.5)
      XCTAssertEqual(frames[4].midX - frames[0].midX, 54.3, accuracy: 0.5)
      XCTAssertEqual(Set(frames.map(\.midY)).count, 4)
      XCTAssertLessThan(frames.last?.midX ?? .infinity, width)
    }
  }

  func testPanelTouches() {
    let layout = KeyLayout(page: .emoji, shifted: false, screen: .init(width: 390))
    XCTAssertNil(layout.key(at: CGPoint(x: 100, y: 100)))
    XCTAssertNil(layout.key(at: CGPoint(x: 100, y: 193)))
    XCTAssertEqual(layout.key(at: CGPoint(x: 10, y: 195)), .korean)
    XCTAssertEqual(layout.key(at: CGPoint(x: 379, y: 231)), .delete)
    for item in layout.rows[0] {
      XCTAssertEqual(layout.key(at: CGPoint(x: item.frame.midX, y: 212)), item.id)
    }
    // 가로 방향에서는 아랫줄 양옆의 빈 곳을 눌러도 한글로 나가거나 지우지 않습니다.
    let wide = KeyLayout(
      page: .emoji, shifted: false, screen: .init(width: 702, compact: true))
    for x: CGFloat in [0, 700] { XCTAssertNil(wide.key(at: CGPoint(x: x, y: 151))) }
  }

  private final class FakeTouch: UITouch {
    var point = CGPoint.zero
    var time = ProcessInfo.processInfo.systemUptime + 1
    override var timestamp: TimeInterval { time }
    override func location(in view: UIView?) -> CGPoint { point }
  }

  /// 메인 화면 크기의 자판에서 이모지 패널을 엽니다. 컨트롤러처럼 [한글]을 누르면 자판으로 돌아갑니다.
  @MainActor
  private final class Panel {
    let view = KeyboardKeysView(frame: CGRect(x: 0, y: 0, width: 390, height: 274))
    var sent: [KeyboardKey] = []

    init() {
      view.onKey = { [weak self] key, _ in
        self?.sent.append(key)
        if key == .korean { self?.view.page = .korean }
      }
      view.layoutIfNeeded()
      open()
    }

    func open() {
      view.page = .emoji
      view.layoutIfNeeded()
      view.emojiGrid?.layoutIfNeeded()
    }

    func cell(_ item: Int, section: Int = 0) throws -> EmojiCell {
      let index = IndexPath(item: item, section: section)
      return try XCTUnwrap(view.emojiGrid?.cellForItem(at: index) as? EmojiCell)
    }

    func down(_ key: KeyboardKey) -> FakeTouch {
      let bar = KeyLayout(page: .emoji, shifted: false, screen: .init(width: 390))
      let frame = bar.rows[0].first { $0.id == key }?.frame ?? .zero
      let touch = FakeTouch()
      touch.point = CGPoint(x: frame.midX, y: frame.midY + 42)
      view.touchesBegan([touch], with: nil)
      return touch
    }

    func up(_ touch: FakeTouch) { view.touchesEnded([touch], with: nil) }
  }

  private func wait(_ seconds: TimeInterval) {
    RunLoop.main.run(until: Date(timeIntervalSinceNow: seconds))
  }

  @MainActor
  func testOpenAndClose() throws {
    let panel = Panel()
    let height = panel.view.keysHeight
    wait(0.06)  // 크기가 막 바뀐 동안에는 자판이 터치를 대신 받습니다.
    let grid = try XCTUnwrap(panel.view.emojiGrid)
    XCTAssertEqual(grid.frame, CGRect(x: 0, y: 46, width: 390, height: 190))
    XCTAssertEqual(
      panel.view.hitTest(CGPoint(x: 30, y: 80), with: nil)?.isDescendant(of: grid), true)

    panel.up(panel.down(.korean))
    XCTAssertEqual(panel.sent, [.korean])
    XCTAssertNil(panel.view.emojiGrid)
    XCTAssertNil(grid.superview)
    XCTAssertEqual(panel.view.keysHeight, height)

    // 여러 번 열고 닫아도 목록이 쌓이지 않습니다.
    let grids = NSHashTable<EmojiGridView>.weakObjects()
    for _ in 0..<30 {
      autoreleasepool {
        panel.open()
        grids.add(panel.view.emojiGrid)
        panel.view.page = .korean
      }
    }
    XCTAssertFalse(panel.view.subviews.contains { $0 is EmojiGridView })
    panel.view.layoutIfNeeded()
    wait(0.1)
    XCTAssertEqual(grids.allObjects.count, 0)
  }

  @MainActor
  func testEmojiTouches() throws {
    let panel = Panel()
    let (first, second) = (try panel.cell(0), try panel.cell(1))
    let touches: Set<UITouch> = [FakeTouch()]
    first.touchesBegan(touches, with: nil)
    XCTAssertTrue(first.isPressed)
    XCTAssertEqual(panel.sent, [])
    first.touchesEnded(touches, with: nil)
    XCTAssertFalse(first.isPressed)
    XCTAssertEqual(panel.sent, [.character("😀")])

    // 넘기기 시작하면 입력하지 않습니다.
    first.touchesBegan(touches, with: nil)
    first.touchesCancelled(touches, with: nil)
    XCTAssertEqual(panel.sent.count, 1)

    // 두 손가락으로 빠르게 번갈아 눌러도 한 번씩 순서대로 들어갑니다.
    panel.sent = []
    first.touchesBegan(touches, with: nil)
    second.touchesBegan(touches, with: nil)
    first.touchesEnded(touches, with: nil)
    let delete = panel.down(.delete)
    second.touchesEnded(touches, with: nil)
    panel.up(delete)
    XCTAssertEqual(panel.sent, [.character("😀"), .character("😃"), .delete])

    // 이모지를 누른 채 한글로 돌아가면 떼어도 다시 들어가지 않습니다.
    panel.sent = []
    first.touchesBegan(touches, with: nil)
    panel.up(panel.down(.korean))
    first.touchesEnded(touches, with: nil)
    XCTAssertEqual(panel.sent, [.character("😀"), .korean])
  }

  @MainActor
  func testTwoFingersOnEmoji() throws {
    let panel = Panel()
    let (first, second) = (try panel.cell(0), try panel.cell(1))
    let touches: Set<UITouch> = [FakeTouch()]
    // 두 이모지에 닿은 채 넘기기 시작하면 아무것도 입력하지 않습니다.
    first.touchesBegan(touches, with: nil)
    second.touchesBegan(touches, with: nil)
    first.touchesCancelled(touches, with: nil)
    second.touchesCancelled(touches, with: nil)
    XCTAssertEqual(panel.sent, [])

    // 나중에 누른 손가락을 먼저 떼어도 누른 순서대로 한 번씩 들어갑니다.
    first.touchesBegan(touches, with: nil)
    second.touchesBegan(touches, with: nil)
    second.touchesEnded(touches, with: nil)
    first.touchesEnded(touches, with: nil)
    XCTAssertEqual(panel.sent, [.character("😀"), .character("😃")])
    XCTAssertFalse(first.isPressed || second.isPressed)
  }

  // 앞 손가락을 떼기 전에 다른 손가락으로 같은 이모지를 눌러도 두 번 들어갑니다.
  @MainActor
  func testSameEmojiWithTwoFingers() throws {
    let panel = Panel()
    let cell = try panel.cell(0)
    XCTAssertTrue(cell.isMultipleTouchEnabled)
    let touches: Set<UITouch> = [FakeTouch()]
    cell.touchesBegan(touches, with: nil)
    cell.touchesBegan(touches, with: nil)
    XCTAssertTrue(cell.isPressed)
    cell.touchesEnded(touches, with: nil)
    cell.touchesEnded(touches, with: nil)
    XCTAssertEqual(panel.sent, [.character("😀"), .character("😀")])
    XCTAssertFalse(cell.isPressed)

    // 두 손가락을 한꺼번에 떼어도 같습니다.
    panel.sent = []
    let both: Set<UITouch> = [FakeTouch(), FakeTouch()]
    cell.touchesBegan(both, with: nil)
    cell.touchesEnded(both, with: nil)
    XCTAssertEqual(panel.sent, [.character("😀"), .character("😀")])
    XCTAssertFalse(cell.isPressed)

    // 두 손가락을 댄 채 넘기기 시작하면 하나도 넣지 않습니다.
    cell.touchesBegan(touches, with: nil)
    cell.touchesBegan(touches, with: nil)
    cell.touchesCancelled(touches, with: nil)
    cell.touchesCancelled(touches, with: nil)
    XCTAssertEqual(panel.sent.count, 2)
    XCTAssertFalse(cell.isPressed)
  }

  // 가로 방향 아랫줄의 빈 곳에 닿아도 누르고 있던 이모지를 넣지 않습니다.
  @MainActor
  func testEmptySpaceKeepsPressedEmoji() throws {
    let panel = Panel()
    let cell = try panel.cell(0)
    let touches: Set<UITouch> = [FakeTouch()]
    cell.touchesBegan(touches, with: nil)
    let empty = FakeTouch()
    empty.point = CGPoint(x: 195, y: 10)
    panel.view.touchesBegan([empty], with: nil)
    XCTAssertEqual(panel.sent, [])
    // 높이가 막 바뀌어 좌표가 확실하지 않을 때도 같습니다.
    let early = FakeTouch()
    early.point = empty.point
    early.time = ProcessInfo.processInfo.systemUptime - 1
    panel.view.touchesBegan([early], with: nil)
    XCTAssertEqual(panel.sent, [])
    XCTAssertTrue(cell.isPressed)
    cell.touchesCancelled(touches, with: nil)
    XCTAssertEqual(panel.sent, [])
  }

  // 화면이 바뀐 뒤 늦게 떼어도 입력하지 않습니다.
  @MainActor
  func testCancelledEmojiIsNotSent() throws {
    let panel = Panel()
    let cell = try panel.cell(0)
    let touches: Set<UITouch> = [FakeTouch()]
    cell.touchesBegan(touches, with: nil)
    panel.view.cancelPresses()
    XCTAssertFalse(cell.isPressed)
    cell.touchesEnded(touches, with: nil)
    cell.touchesBegan(touches, with: nil)
    panel.view.page = .korean
    cell.touchesEnded(touches, with: nil)
    XCTAssertEqual(panel.sent, [])
  }

  // 높이가 막 바뀌어 아직 정해지지 않은 삭제보다 이모지가 먼저 들어가면 그 이모지가 지워집니다.
  @MainActor
  func testEmojiWaitsForEarlierDelete() throws {
    let panel = Panel()
    let cell = try panel.cell(0)
    let delete = FakeTouch()
    let bar = KeyLayout(page: .emoji, shifted: false, screen: .init(width: 390))
    let frame = try XCTUnwrap(bar.rows[0].last?.frame)
    delete.point = CGPoint(x: frame.midX, y: frame.midY + 42)
    delete.time = ProcessInfo.processInfo.systemUptime - 1
    panel.view.touchesBegan([delete], with: nil)
    let touches: Set<UITouch> = [FakeTouch()]
    cell.touchesBegan(touches, with: nil)
    cell.touchesEnded(touches, with: nil)
    XCTAssertEqual(panel.sent, [])
    delete.time += 2
    panel.up(delete)
    XCTAssertEqual(panel.sent, [.delete, .character("😀")])
    wait(0.6)
    XCTAssertEqual(panel.sent.count, 2)
  }

  @MainActor
  func testCategories() throws {
    let panel = Panel()
    let grid = try XCTUnwrap(panel.view.emojiGrid)
    for category in EmojiCategory.allCases + [.people] {
      panel.up(panel.down(.category(category)))
      XCTAssertEqual(grid.category, category)
      grid.layoutIfNeeded()
      XCTAssertTrue(
        grid.indexPathsForVisibleItems.contains(IndexPath(item: 0, section: category.rawValue)))
      XCTAssertLessThan(grid.visibleCells.count, 60)
      panel.view.layoutIfNeeded()
      let selected = (panel.view.accessibilityElements ?? [])
        .compactMap { $0 as? UIAccessibilityElement }
        .filter { $0.accessibilityTraits.contains(.selected) }
      XCTAssertEqual(selected.map(\.accessibilityLabel), [category.name])
    }
    XCTAssertEqual(panel.sent, [])
  }

  @MainActor
  func testRotationKeepsPosition() {
    let grid = EmojiGridView()
    func rotate(width: CGFloat, height: CGFloat) -> Character? {
      grid.compact = height < 150
      grid.frame = CGRect(x: 0, y: 0, width: width, height: height)
      grid.layoutIfNeeded()
      return grid.emoji(at: CGPoint(x: grid.contentOffset.x + 18, y: 20))
    }
    XCTAssertEqual(rotate(width: 390, height: 194), "😀")
    grid.show(.food)
    for _ in 0..<3 {
      XCTAssertEqual(rotate(width: 874, height: 134), "🍏")
      XCTAssertEqual(rotate(width: 390, height: 194), "🍏")
    }
    XCTAssertEqual(grid.category, .food)
  }

  @MainActor
  func testDeleteStopsWithPanel() {
    let panel = Panel()
    let delete = panel.down(.delete)
    wait(0.65)
    XCTAssertGreaterThan(panel.sent.count, 1)
    // 지우기를 누른 채 다른 손가락으로 한글로 돌아갑니다.
    panel.up(panel.down(.korean))
    let count = panel.sent.count
    wait(0.6)
    XCTAssertEqual(panel.sent.count, count)
    panel.up(delete)
    XCTAssertEqual(panel.sent.count, count)

    panel.open()
    panel.up(panel.down(.delete))
    wait(0.6)
    XCTAssertEqual(panel.sent.count, count + 1)
  }

  // 키보드 높이가 막 바뀌었을 때는 자판이 대신 받아 뗄 때의 위치로 정합니다.
  @MainActor
  func testEmojiWhileResizing() throws {
    let panel = Panel()
    let grid = try XCTUnwrap(panel.view.emojiGrid)
    let cell = try panel.cell(1)
    let touch = FakeTouch()
    touch.time = ProcessInfo.processInfo.systemUptime - 1
    touch.point = grid.convert(cell.center, to: panel.view)
    touch.point.y += 45
    panel.view.touchesBegan([touch], with: nil)
    XCTAssertEqual(panel.sent, [])
    touch.time += 2
    touch.point.y -= 45
    panel.view.touchesEnded([touch], with: nil)
    XCTAssertEqual(panel.sent, [.character("😃")])

    // 그 사이에 넘기려 한 손가락은 이모지를 넣지 않습니다.
    let swipe = FakeTouch()
    swipe.time = ProcessInfo.processInfo.systemUptime - 1
    swipe.point = grid.convert(cell.center, to: panel.view)
    panel.view.touchesBegan([swipe], with: nil)
    swipe.time += 2
    swipe.point.x += 30
    panel.view.touchesMoved([swipe], with: nil)
    panel.up(swipe)
    // 움직였다는 알림 없이 떼어도 같습니다.
    swipe.time -= 2
    panel.view.touchesBegan([swipe], with: nil)
    swipe.time += 2
    swipe.point.x -= 30
    panel.up(swipe)
    XCTAssertEqual(panel.sent.count, 1)
  }

  /// 앱과 같이 쓰는 글꼴로 그리면 약 90MB가 쌓입니다. 목록 전체를 그려도 키보드가 종료되지 않아야 합니다.
  func testDrawingAllEmojiKeepsMemoryLow() throws {
    func footprint() -> Double {
      var info = task_vm_info_data_t()
      var count = mach_msg_type_number_t(
        MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<integer_t>.size)
      let result = withUnsafeMutablePointer(to: &info) {
        $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
          task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count)
        }
      }
      return result == KERN_SUCCESS ? Double(info.phys_footprint) / 1_048_576 : .nan
    }
    // 글꼴 파일을 열지 못하는 경우도 함께 확인합니다.
    for (url, limit) in [(EmojiRenderer.fontURL, 25.0), (nil, 50.0)] {
      let renderer = EmojiRenderer(url: url)
      let start = footprint()
      var peak = start
      for emoji in EmojiList.sections.flatMap({ $0 }) {
        autoreleasepool { _ = renderer.image(for: emoji, scale: 3) }
        peak = max(peak, footprint())
      }
      XCTAssertLessThan(peak - start, limit)
    }
  }

  /// 따로 연 글꼴로 그려도 시스템 글꼴과 같은 그림이어야 합니다.
  func testSeparateFontDrawsSameEmoji() throws {
    let (own, shared) = (EmojiRenderer(), EmojiRenderer(url: nil))
    for emoji: Character in ["😀", "🇰🇷", "👨‍👩‍👧‍👦", "🏴‍☠️", "1️⃣", "👩‍❤️‍👨", "☺️"] {
      let images = [own, shared].map { $0.image(for: emoji, scale: 1.5) }
      XCTAssertEqual(images[0].pngData(), images[1].pngData(), "\(emoji)")
    }
    XCTAssertEqual(own.image(for: "😀", scale: 3).scale, 3)
    XCTAssertLessThan(shared.image(for: "😀", scale: 3).scale, 2)
    // 화면 배율을 아직 모르면 기본 배율로 그립니다.
    XCTAssertGreaterThan(own.image(for: "😀", scale: 0).scale, 0)
    XCTAssertLessThanOrEqual(shared.image(for: "😀", scale: 0).scale, 2)
  }

  /// 글꼴을 한 번 다시 열지 못해도 다음 차례에 다시 시도합니다.
  func testFontReopensAfterFailure() {
    var opened = 0
    let renderer = EmojiRenderer { source in
      opened += 1
      return opened == 2 ? nil : EmojiRenderer.open(source)
    }
    for _ in 0..<201 { autoreleasepool { _ = renderer.image(for: "😀", scale: 1) } }
    XCTAssertEqual(opened, 3)
  }

  func testWordDeletion() {
    XCTAssertEqual(WordDeletion.count(before: ""), 1)
    XCTAssertEqual(WordDeletion.count(before: "맛있게 드셔 주셔서"), 7)
    XCTAssertEqual(WordDeletion.count(before: "가 나 다  "), 6)
    XCTAssertEqual(WordDeletion.count(before: "첫 줄\n둘째"), 5)
    XCTAssertEqual(WordDeletion.count(before: "전화 02-123"), 9)
    // 붙어 있는 이모지를 한꺼번에 지우지 않습니다.
    XCTAssertEqual(WordDeletion.count(before: "감사합니다 😀😀😀😀😀"), 2)
    XCTAssertEqual(WordDeletion.count(before: "👍🏽🇰🇷👨‍👩‍👧‍👦1️⃣"), 2)
    XCTAssertEqual(WordDeletion.count(before: "또 감사합니다😀"), 7)
    XCTAssertEqual(WordDeletion.count(before: "😀감사합니다 또"), 7)
    // 키캡은 FE0F가 없어도 이모지이고, FE0E가 붙으면 글자입니다.
    XCTAssertEqual(WordDeletion.count(before: "가1\u{20E3}나"), 2)
    XCTAssertEqual(WordDeletion.count(before: "가1\u{FE0F}\u{20E3}나"), 2)
    XCTAssertEqual(WordDeletion.count(before: "가\u{231A}\u{FE0E}나"), 3)
  }

  @MainActor
  func testAccessibility() throws {
    let panel = Panel()
    XCTAssertTrue(panel.view.accessibilityElements?.first is EmojiGridView)
    XCTAssertEqual(panel.view.accessibilityElements?.count, 11)
    let cell = try panel.cell(0)
    XCTAssertTrue(cell.isAccessibilityElement)
    XCTAssertEqual(cell.accessibilityLabel, "😀")
    XCTAssertTrue(cell.accessibilityActivate())
    XCTAssertEqual(panel.sent, [.character("😀")])
  }

  /// iOS 27 기본 이모지 자판에서 이모지를 누르고 있을 때의 색입니다.
  @MainActor
  func testPressedColorFollowsAppearance() {
    for (style, value) in [(UIUserInterfaceStyle.light, 0xC0C0C4), (.dark, 0x797979)] {
      let traits = UITraitCollection(userInterfaceStyle: style)
      var (red, green, blue) = (CGFloat(0), CGFloat(0), CGFloat(0))
      UIColor(.pressedEmoji).resolvedColor(with: traits)
        .getRed(&red, green: &green, blue: &blue, alpha: nil)
      XCTAssertEqual(
        [red, green, blue].map { Int(($0 * 255).rounded()) },
        [value >> 16, value >> 8 & 0xFF, value & 0xFF])
    }
  }
}
