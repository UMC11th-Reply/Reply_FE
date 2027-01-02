import SwiftUI
import XCTest

@testable import ReplyKeyboardUI

/// 화면에 보이거나 VoiceOver가 읽는 문구와 버튼 구성을 Figma와 맞춥니다.
@MainActor
final class WordingTests: XCTestCase {
  /// 화면을 이루는 값에서 원하는 타입을 순서대로 모읍니다.
  private func find<Value>(_ type: Value.Type, in root: Any) -> [Value] {
    if let value = root as? Value { return [value] }
    return Mirror(reflecting: root).children.flatMap { find(type, in: $0.value) }
  }

  func testConversionIsCalledAutomatic() throws {
    var notices: [String] = []
    let toolbar = MainToolbar(notice: nil, onGenerate: {}, onNotice: { notices.append($0) })
    let buttons = find(ToolbarIconButton.self, in: toolbar.body)
    XCTAssertEqual(buttons.map(\.label), ["답글 자동 생성", "기본 문구", "AI 자동 변환"])
    let convert = try XCTUnwrap(buttons.last)
    XCTAssertEqual(convert.unavailable, "준비 중")
    convert.action()
    XCTAssertEqual(notices, ["AI 자동 변환은 준비 중이에요"])
  }

  func testSituationPickerHasNoResetButton() {
    let original = ReviewClassification(.serious, reason: .hygiene)
    let changed = ReviewClassification(.partial, reason: .hygiene)
    for (selection, canApply) in [(original, false), (changed, true)] {
      var cancelled = 0
      let picker = SituationPicker(
        original: original, selection: selection,
        update: { _ in XCTFail("선택을 바꾸는 버튼은 상황과 세부 원인 칩뿐입니다") },
        cancel: { cancelled += 1 }, apply: canApply ? {} : nil)
      let buttons = find(ToolbarIconButton.self, in: picker.body)
      XCTAssertEqual(buttons.map(\.label), ["뒤로가기"])
      buttons.forEach { $0.action() }
      XCTAssertEqual(cancelled, 1)

      let texts = find(String.self, in: picker.body)
      XCTAssertEqual(texts.contains("이 상황으로 다시 만들기"), canApply)
      XCTAssertFalse(texts.contains("다시 생성하기"))
    }
  }
}
