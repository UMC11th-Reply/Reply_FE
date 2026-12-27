/// 기본 문구의 상황 탭 하나입니다. 탭과 문구는 배열 순서대로 보여 줍니다.
public struct PhraseCategory {
  public let name: String
  public let phrases: [String]

  public init(_ name: String, phrases: [String]) {
    self.name = name
    self.phrases = phrases
  }

  /// 예시 문구입니다. 앱의 기본 문구 관리(G105)와 연동하면 기기에 저장한 문구로 바꿉니다.
  public static let examples = [
    PhraseCategory(
      "칭찬",
      phrases: [
        "맛있게 드셔 주셔서 감사합니다! 다음에도 정성껏 준비할게요.",
        "좋은 리뷰 남겨 주셔서 감사해요. 늘 같은 맛으로 보답하겠습니다.",
        "따뜻한 말씀 덕분에 힘이 납니다. 또 찾아주세요!",
        "사진까지 올려 주셔서 감사해요. 다음 주문도 맛있게 준비할게요.",
        "단골이 되어 주셔서 감사합니다. 늘 건강하세요!",
      ]),
    PhraseCategory(
      "불만",
      phrases: [
        "불편을 드려 죄송합니다. 말씀해 주신 부분을 꼼꼼히 확인하겠습니다.",
        "기대에 미치지 못해 죄송합니다. 더 나은 모습으로 보답하겠습니다.",
      ]),
    PhraseCategory("요구", phrases: ["소중한 의견 감사합니다. 말씀해 주신 내용을 잘 살펴보겠습니다."]),
    PhraseCategory("재주문 감사", phrases: ["다시 찾아 주셔서 감사합니다! 이번에도 맛있게 드셨기를 바라요."]),
  ]
}

/// 선택한 상황 탭과 그 탭의 문구입니다. 처음에는 첫 탭을 선택합니다.
public struct PhraseTabs {
  public let categories: [PhraseCategory]
  public var selected = 0

  public init(_ categories: [PhraseCategory]) { self.categories = categories }

  public var phrases: [String] {
    categories.indices.contains(selected) ? categories[selected].phrases : []
  }
}
