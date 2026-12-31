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
}
