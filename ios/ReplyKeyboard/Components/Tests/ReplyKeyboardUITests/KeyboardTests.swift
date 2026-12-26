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
    check(KoreanKeys(shifted: false) { _ in }, width: 320, height: 220)
    check(StarDropdown(rating: nil) { _ in }, width: 56, height: 243)
    check(ReviewPasteField(review: "") {}, width: 240, height: 36)
    check(StrategyCard("답글 내용") {}, width: 358, height: 47)
    check(StrategyCard("답글 내용", warning: "주의") {}, width: 358, height: 69)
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
  }

  func testRows() {
    XCTAssertEqual(KoreanKeys.rows(shifted: false), ["ㅂㅈㄷㄱㅅㅛㅕㅑㅐㅔ", "ㅁㄴㅇㄹㅎㅗㅓㅏㅣ", "ㅋㅌㅊㅍㅠㅜㅡ"])
    XCTAssertEqual(KoreanKeys.rows(shifted: true).first, "ㅃㅉㄸㄲㅆㅛㅕㅑㅒㅖ")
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
        KoreanKeys(shifted: false) { _ in }.frame(width: 370)
      }.frame(width: 358).padding(16).background(Color(rgb: 0xDADADA)))
    renderer.scale = 2
    let image = try XCTUnwrap(renderer.uiImage)
    XCTAssertEqual(image.size.width, 390, accuracy: 1)
    let attachment = XCTAttachment(image: image)
    attachment.lifetime = .keepAlways
    add(attachment)
  }
}
