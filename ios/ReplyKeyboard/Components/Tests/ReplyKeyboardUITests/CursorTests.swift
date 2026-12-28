import UIKit
import XCTest

@testable import ReplyKeyboardUI

final class CursorTests: XCTestCase {
  private final class FakeTouch: UITouch {
    var point = CGPoint.zero
    var time = ProcessInfo.processInfo.systemUptime + 1
    override var timestamp: TimeInterval { time }
    override func location(in view: UIView?) -> CGPoint { point }
  }

  /// 메인 화면 크기의 자판에 손가락을 대고 움직입니다.
  @MainActor
  private final class Typing {
    let view = KeyboardKeysView(frame: CGRect(x: 0, y: 0, width: 390, height: 274))
    private(set) var sent: [KeyboardKey] = []
    private(set) var starts = 0
    private(set) var moves: [CGPoint] = []
    private(set) var cancels = 0
    var allows = true
    private let keys: [KeyLayout.Item]

    init(page: KeyboardPage = .korean) {
      view.page = page
      view.layoutIfNeeded()
      keys = KeyLayout(page: page, shifted: false, screen: .init(width: 390)).rows.flatMap { $0 }
      view.onKey = { [weak self] key, _ in self?.sent.append(key) }
      view.onCursorStart = { [weak self] _ in
        self?.starts += 1
        return self?.allows ?? false
      }
      view.onCursorMove = { [weak self] point, _ in self?.moves.append(point) }
      view.onCursorCancel = { [weak self] in self?.cancels += 1 }
    }

    func down(_ key: KeyboardKey, at time: TimeInterval? = nil) -> FakeTouch {
      let touch = FakeTouch()
      if let time { touch.time = time }
      let frame = keys.first { $0.id == key }?.frame ?? .zero
      touch.point = CGPoint(x: frame.midX, y: frame.midY + view.bounds.height - view.keysHeight)
      view.touchesBegan([touch], with: nil)
      return touch
    }

    func move(_ touch: FakeTouch, dx: CGFloat, dy: CGFloat = 0) {
      touch.point.x += dx
      touch.point.y += dy
      touch.time += 0.1
      view.touchesMoved([touch], with: nil)
    }

    func up(_ touch: FakeTouch) { view.touchesEnded([touch], with: nil) }
  }

  private func wait(_ seconds: TimeInterval = 0.45) {
    RunLoop.main.run(until: Date(timeIntervalSinceNow: seconds))
  }

  @MainActor
  func testShortTapsTypeSpaces() throws {
    let typing = Typing()
    for _ in 0..<5 {
      typing.up(typing.down(.space))
      wait(0.1)
    }
    // 테스트가 느리게 돌아도 결과가 같도록, 기다리지 않고 커서 이동을 시작할 시각을 봅니다.
    let before = Date()
    let touch = typing.down(.space)
    let after = Date()
    let start = try XCTUnwrap(typing.view.cursorWait?.timer.fireDate)
    XCTAssertGreaterThan(start, before.addingTimeInterval(0.369))
    XCTAssertLessThan(start, after.addingTimeInterval(0.371))
    typing.up(touch)
    wait()
    XCTAssertEqual(typing.sent, Array(repeating: .space, count: 6))
    XCTAssertEqual(typing.starts, 0)
  }

  @MainActor
  func testLongPressMovesCursorWithoutTyping() {
    let typing = Typing()
    let touch = typing.down(.space)
    let start = touch.point
    wait()
    XCTAssertEqual(typing.starts, 1)
    XCTAssertTrue(typing.view.shownKeys.isEmpty)
    typing.move(touch, dx: 30)
    typing.move(touch, dx: -50, dy: -80)
    // 커서를 옮기는 동안 닿은 다른 손가락은 입력하지 않습니다.
    typing.up(typing.down(.character("ㅂ")))
    typing.up(typing.down(.delete))
    typing.up(touch)
    XCTAssertEqual(typing.cancels, 0, "손가락을 떼면 남은 거리는 마저 옮깁니다")
    XCTAssertEqual(
      typing.moves,
      [(30, 0), (-20, -80), (-20, -80)].map { CGPoint(x: start.x + $0.0, y: start.y + $0.1) })
    XCTAssertEqual(typing.sent, [])

    // 떼면 바로 다시 입력할 수 있습니다.
    typing.up(typing.down(.character("ㅂ")))
    typing.up(typing.down(.space))
    XCTAssertEqual(typing.sent, [.character("ㅂ"), .space])
  }

  @MainActor
  func testMovingBeforeLongPressKeepsTyping() {
    let near = Typing()
    var touch = near.down(.space)
    near.move(touch, dx: 10)
    wait()
    near.up(touch)
    XCTAssertEqual(near.starts, 1)
    XCTAssertEqual(near.sent, [])

    // 멀리 움직였다가 제자리로 돌아와도 시작하지 않습니다.
    for back in [0, -30] as [CGFloat] {
      let far = Typing()
      touch = far.down(.space)
      far.move(touch, dx: 30)
      far.move(touch, dx: back)
      wait()
      far.up(touch)
      XCTAssertEqual(far.starts, 0)
      XCTAssertEqual(far.sent, [.space])
    }
  }

  /// 키보드 크기가 막 바뀌어 좌표가 확실하지 않은 스페이스로는 시작하지 않습니다.
  @MainActor
  func testUnsettledSpaceDoesNotStartCursorMode() {
    let typing = Typing()
    let resized = ProcessInfo.processInfo.systemUptime
    typing.view.frame.size.height += 40
    typing.view.layoutIfNeeded()
    let touch = typing.down(.space, at: resized + 0.01)
    wait()
    XCTAssertEqual(typing.starts, 0)
    touch.time = resized + 1
    typing.up(touch)
    XCTAssertEqual(typing.sent, [.space])
  }

  @MainActor
  func testOtherKeysPreventCursorMode() {
    // 스페이스를 누른 채 다른 키를 치면 띄어쓰기가 먼저 들어갑니다.
    let rollover = Typing()
    let space = rollover.down(.space)
    let letter = rollover.down(.character("ㄱ"))
    wait()
    rollover.up(space)
    rollover.up(letter)
    XCTAssertEqual(rollover.sent, [.space, .character("ㄱ")])
    XCTAssertEqual(rollover.starts, 0)

    // Shift나 지우기를 누르고 있으면 그 동작을 이어 갑니다.
    for key in [KeyboardKey.shift, .delete] {
      let holding = Typing()
      let first = holding.down(key)
      let space = holding.down(.space)
      wait()
      holding.up(space)
      holding.up(first)
      XCTAssertEqual(holding.starts, 0)
      XCTAssertEqual(holding.sent.filter { $0 == .space }, [.space])
    }
  }

  @MainActor
  func testRefusedStartTypesSpace() {
    let typing = Typing()
    typing.allows = false
    let touch = typing.down(.space)
    wait()
    typing.up(touch)
    XCTAssertEqual(typing.sent, [.space])
    XCTAssertEqual(typing.moves, [])
  }

  @MainActor
  func testInterruptionsEndCursorMode() {
    // 시작하기 전에 중단되면 누르고 있던 스페이스를 입력하는지도 정해 둡니다.
    let interruptions: [(name: String, keepsSpace: Bool, run: (Typing, FakeTouch) -> Void)] = [
      ("터치 취소", false, { typing, touch in typing.view.touchesCancelled([touch], with: nil) }),
      ("누른 키 취소", false, { typing, _ in typing.view.cancelPresses() }),
      ("커서 이동 중단", true, { typing, _ in typing.view.stopMovingCursor() }),
      (
        "화면 회전", true,
        { typing, _ in
          typing.view.frame.size.width = 844
          typing.view.layoutIfNeeded()
          typing.view.frame.size.width = 390
          typing.view.layoutIfNeeded()
        }
      ),
    ]
    for (name, keepsSpace, interrupt) in interruptions {
      for started in [true, false] {
        let typing = Typing()
        let touch = typing.down(.space)
        if started { wait() }
        interrupt(typing, touch)
        if started { XCTAssertGreaterThan(typing.cancels, 0, name) }
        wait()
        // 시작한 뒤에는 어떤 이유로 끝나도 그 손가락이 아무것도 입력하지 않습니다.
        if started { typing.move(touch, dx: 40) }
        typing.up(touch)
        XCTAssertEqual(typing.starts, started ? 1 : 0, name)
        XCTAssertEqual(typing.moves, [], name)
        let sent: [KeyboardKey] = !started && keepsSpace ? [.space] : []
        XCTAssertEqual(typing.sent, sent, name)
        typing.up(typing.down(.character("ㅂ")))
        XCTAssertEqual(typing.sent, sent + [.character("ㅂ")], name)
      }
    }
  }

  /// 손가락을 뗀 뒤에도 남은 이동과 그 뒤의 동작을 버릴 수 있게 알립니다. 화면을 바꿀 때 씁니다.
  @MainActor
  func testStoppingAfterLiftStillCancels() {
    let typing = Typing()
    let touch = typing.down(.space)
    wait()
    typing.move(touch, dx: 30)
    typing.up(touch)
    XCTAssertEqual(typing.cancels, 0)
    typing.view.stopMovingCursor()
    XCTAssertEqual(typing.cancels, 1)
    typing.up(typing.down(.space))
    XCTAssertEqual(typing.sent, [.space])
  }

  private final class Haptic: UIImpactFeedbackGenerator {
    var count = 0
    override func impactOccurred() { count += 1 }
  }

  /// 진동은 커서 이동을 시작할 때 한 번만 납니다.
  @MainActor
  func testHapticOnlyWhenCursorModeStarts() {
    for allowed in [true, false] {
      let typing = Typing()
      let haptic = Haptic()
      typing.view.cursorHaptic = haptic
      typing.view.allowsHaptics = allowed
      typing.up(typing.down(.space))
      XCTAssertEqual(haptic.count, 0)
      let touch = typing.down(.space)
      wait()
      XCTAssertEqual(haptic.count, allowed ? 1 : 0)
      typing.move(touch, dx: 40, dy: -40)
      typing.up(touch)
      XCTAssertEqual(haptic.count, allowed ? 1 : 0)
      // 시작하지 못하면 진동도 없습니다.
      typing.allows = false
      let refused = typing.down(.space)
      wait()
      typing.up(refused)
      XCTAssertEqual(haptic.count, allowed ? 1 : 0)
    }
  }
}
