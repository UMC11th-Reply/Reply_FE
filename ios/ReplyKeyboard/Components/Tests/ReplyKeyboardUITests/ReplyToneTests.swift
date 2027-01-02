import SwiftUI
import XCTest

@testable import ReplyKeyboardUI

final class ReplyToneTests: XCTestCase {
  func testTonesMatchAppAndServer() {
    XCTAssertEqual(ReplyTone.allCases, [.friendly, .polite, .simple, .cheerful, .personal])
    XCTAssertEqual(ReplyTone.allCases.map(\.title), ["친근함", "정중함", "담백함", "유쾌함", "내 말투"])
    XCTAssertEqual(
      ReplyTone.allCases.map(\.progress),
      [
        "친근한 답글 준비 중...", "정중한 답글 준비 중...", "담백한 답글 준비 중...", "유쾌한 답글 준비 중...",
        "내 말투 답글 준비 중...",
      ])
  }

  func testPersonalFollowsPersonalAvailable() {
    XCTAssertEqual(ReplyTone.available(personalAvailable: true), ReplyTone.allCases)
    XCTAssertEqual(
      ReplyTone.available(personalAvailable: false), [.friendly, .polite, .simple, .cheerful])
  }

  /// 좁은 화면에서도 칩이 줄어들지 않고 마지막 칩까지 밀어서 볼 수 있어야 합니다.
  @MainActor
  func testToneTabsScroll() throws {
    let chips = ReplyTone.allCases.map { tone in
      UIHostingController(rootView: CategoryTab(tone.title, selected: false) {})
        .sizeThatFits(in: CGSize(width: 900, height: 900))
    }
    XCTAssertEqual(chips.map(\.height), Array(repeating: 36, count: 5))
    // 칩 사이 8pt씩 네 곳, 양 끝 14pt입니다.
    let content = chips.reduce(CGFloat(60)) { $0 + $1.width }

    for width: CGFloat in [262, 320, 375, 393] {
      for available in [[], ReplyTone.allCases] {
        let scroll = try scrollView(
          ToneTabs(available: available, spacing: 8, leading: 14) { _ in }, width: width)
        XCTAssertEqual(scroll.bounds.width, width, accuracy: 1)
        XCTAssertEqual(scroll.contentSize.width, content, accuracy: 1)
        XCTAssertTrue(scroll.isScrollEnabled)
      }
    }
  }

  /// 준비 중 화면은 고른 말투가 화면 밖에 있으면 보이는 위치로 옮겨서 시작합니다.
  /// 화면이 열린 뒤에 말투를 바꿀 때의 이동은 애니메이션이라 화면이 없는 테스트에서는 확인할 수 없습니다.
  @MainActor
  func testToneTabsShowSelected() throws {
    func scroll(_ tone: ReplyTone) throws -> UIScrollView {
      try scrollView(
        ToneTabs(selected: tone, available: ReplyTone.allCases, spacing: 8, leading: 4) { _ in },
        width: 262)
    }
    XCTAssertEqual(try scroll(.friendly).contentOffset.x, 0, accuracy: 1)
    let last = try scroll(.personal)
    XCTAssertEqual(last.contentOffset.x, last.contentSize.width - 262, accuracy: 1)
  }

  @MainActor
  private func scrollView(_ tabs: ToneTabs, width: CGFloat) throws -> UIScrollView {
    let window = UIWindow(frame: CGRect(x: 0, y: 0, width: width, height: 36))
    window.rootViewController = UIHostingController(rootView: tabs)
    window.isHidden = false
    window.layoutIfNeeded()
    RunLoop.main.run(until: Date().addingTimeInterval(0.2))
    func find(_ view: UIView) -> UIScrollView? {
      view as? UIScrollView ?? view.subviews.lazy.compactMap(find).first
    }
    return try XCTUnwrap(find(window))
  }
}
