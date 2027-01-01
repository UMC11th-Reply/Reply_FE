import SwiftUI

public struct ReviewToolbar: View {
  let review: String
  let rating: Int?
  let picking: Bool
  let tones: [ReplyTone]
  let notice: String?
  let onBack: () -> Void
  let onPaste: () -> Void
  let onRating: () -> Void
  let onTone: (ReplyTone) -> Void

  /// - Parameter tones: 리뷰를 붙여넣은 뒤 고를 수 있는 말투입니다.
  public init(
    review: String, rating: Int?, picking: Bool, tones: [ReplyTone], notice: String?,
    onBack: @escaping () -> Void, onPaste: @escaping () -> Void,
    onRating: @escaping () -> Void, onTone: @escaping (ReplyTone) -> Void
  ) {
    self.review = review
    self.rating = rating
    self.picking = picking
    self.tones = tones
    self.notice = notice
    self.onBack = onBack
    self.onPaste = onPaste
    self.onRating = onRating
    self.onTone = onTone
  }

  public var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      HStack(spacing: 8) {
        ToolbarIconButton(.back, label: "뒤로가기", action: onBack)
        ReviewPasteField(review: review, onPaste: onPaste)
        StarButton(rating: rating, action: onRating).fixedSize()
      }.padding(.horizontal, 14)
      ToneTabs(
        available: review.isEmpty || picking ? [] : tones, spacing: 6, leading: 14, onTone: onTone
      ).padding(.top, 1)
    }.padding(.top, 5).padding(.bottom, 1)
      .overlay(alignment: .bottom) { NoticeToast(notice) }
  }
}

/// 키보드 전체를 덮어 뒤쪽 자판 입력을 막고, 별점 버튼 아래에 드롭다운을 표시합니다.
public struct RatingPicker: View {
  let rating: Int?
  let onSelect: (Int?) -> Void
  let onClose: () -> Void
  private let top: CGFloat = 47

  public init(rating: Int?, onSelect: @escaping (Int?) -> Void, onClose: @escaping () -> Void) {
    self.rating = rating
    self.onSelect = onSelect
    self.onClose = onClose
  }

  public var body: some View {
    GeometryReader { area in
      ZStack(alignment: .topTrailing) {
        Color.black.opacity(0.18).padding(.top, top)
          .contentShape(Rectangle()).onTapGesture(perform: onClose)
          .accessibilityElement().accessibilityLabel("별점 선택 닫기")
          .accessibilityAddTraits(.isButton).accessibilityAction(.default, onClose)
        // 가로 방향에서는 키보드가 낮아 초기화 버튼까지 보이도록 줄 높이를 줄입니다.
        StarDropdown(
          rating: rating, rowHeight: min(36, max(20, (area.size.height - top - 67) / 5)),
          onSelect: onSelect
        ).padding(.top, top).padding(.trailing, 9)
      }
    }
  }
}
