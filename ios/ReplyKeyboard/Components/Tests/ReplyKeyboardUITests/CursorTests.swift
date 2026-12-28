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
    }

    func down(_ key: KeyboardKey) -> FakeTouch {
      let touch = FakeTouch()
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
  func testShortTapsTypeSpaces() {
    let typing = Typing()
    for _ in 0..<5 {
      typing.up(typing.down(.space))
      wait(0.1)
    }
    let touch = typing.down(.space)
    wait(0.25)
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

    let far = Typing()
    touch = far.down(.space)
    far.move(touch, dx: 30)
    wait()
    far.up(touch)
    XCTAssertEqual(far.starts, 0)
    XCTAssertEqual(far.sent, [.space])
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
    let interruptions: [(Typing, FakeTouch) -> Void] = [
      { typing, touch in typing.view.touchesCancelled([touch], with: nil) },
      { typing, _ in typing.view.cancelPresses() },
      { typing, _ in typing.view.stopMovingCursor() },
      { typing, _ in
        typing.view.frame.size.width = 844
        typing.view.layoutIfNeeded()
        typing.view.frame.size.width = 390
        typing.view.layoutIfNeeded()
      },
    ]
    for interrupt in interruptions {
      for started in [true, false] {
        let typing = Typing()
        let touch = typing.down(.space)
        if started { wait() }
        interrupt(typing, touch)
        if !started, typing.view.shownKeys.contains(.space) {
          // 시작하기 전에 화면만 바뀌면 누른 스페이스는 그대로 입력합니다.
          wait()
          XCTAssertEqual(typing.starts, 0)
          typing.up(touch)
          XCTAssertEqual(typing.sent, [.space])
          continue
        }
        typing.move(touch, dx: 40)
        wait()
        typing.up(touch)
        XCTAssertEqual(typing.starts, started ? 1 : 0)
        XCTAssertEqual(typing.moves, [])
        XCTAssertEqual(typing.sent, [])
        typing.up(typing.down(.character("ㅂ")))
        XCTAssertEqual(typing.sent, [.character("ㅂ")])
      }
    }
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
