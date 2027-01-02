/// 기본 문구의 상황 탭 하나입니다. 탭과 문구는 배열 순서대로 보여 줍니다.
public struct PhraseCategory {
  public let name: String
  public let phrases: [String]

  public init(_ name: String, phrases: [String]) {
    self.name = name
    self.phrases = phrases
  }

  /// 초기 기본 문구(G105)입니다. 앱의 `defaultPhraseCategories`와 같게 둡니다.
  public static let defaults = [
    PhraseCategory(
      "칭찬",
      phrases: [
        "맛있게 드셔 주셔서 감사해요! 또 찾아 주세요 :)",
        "좋은 리뷰 남겨 주셔서 힘이 나요. 감사합니다!",
      ]),
    PhraseCategory(
      "불만",
      phrases: [
        "불편을 드려 정말 죄송합니다. 말씀해 주신 부분은 바로 확인하겠습니다.",
        "기대에 미치지 못해 죄송합니다. 더 나은 모습으로 보답하겠습니다.",
      ]),
    PhraseCategory(
      "요구",
      phrases: [
        "소중한 의견 감사합니다. 말씀해 주신 내용은 꼭 살펴보겠습니다.",
        "좋은 제안 고맙습니다. 반영할 수 있는지 확인해 보겠습니다.",
      ]),
    PhraseCategory(
      "재주문 감사",
      phrases: [
        "다시 찾아 주셔서 정말 감사합니다. 늘 한결같이 준비하겠습니다.",
        "또 들러 주셔서 힘이 납니다. 다음에도 잘 부탁드려요 :)",
      ]),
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
