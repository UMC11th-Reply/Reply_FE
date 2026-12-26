import SwiftUI

public struct ReviewToolbar: View {
  let review: String
  let rating: Int?
  let picking: Bool
  let notice: String?
  let onBack: () -> Void
  let onPaste: () -> Void
  let onRating: () -> Void
  let onTone: (String) -> Void

  public init(
    review: String, rating: Int?, picking: Bool, notice: String?,
    onBack: @escaping () -> Void, onPaste: @escaping () -> Void,
    onRating: @escaping () -> Void, onTone: @escaping (String) -> Void
  ) {
    self.review = review
    self.rating = rating
    self.picking = picking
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
      }
      HStack(spacing: 6) {
        ForEach(["정중하게", "친근하게", "짧게"], id: \.self) { tone in
          CategoryTab(tone) { onTone(tone) }
        }
      }.disabled(review.isEmpty || picking).padding(.top, 1).padding(.bottom, 3)
    }.padding(.horizontal, 14).padding(.top, 9).padding(.bottom, 6)
      .overlay(alignment: .bottom) {
        if let notice {
          Text(notice).labelStyle(14, 500, .white).multilineTextAlignment(.center)
            .padding(.horizontal, 18).padding(.vertical, 8)
            .background(RoundedRectangle(cornerRadius: 12).fill(Color.primaryInk))
            .opacity(0.92).padding(.bottom, 8).allowsHitTesting(false)
            // 두 줄 안내는 Figma처럼 자판 첫 줄에 걸치게 내려 말투 버튼을 덜 가립니다.
            .offset(y: notice.contains("\n") ? 45 : 0)
        }
      }
  }
}

/// 키보드 전체를 덮어 뒤쪽 자판 입력을 막고, 별점 버튼 아래에 드롭다운을 표시합니다.
public struct RatingPicker: View {
  let rating: Int?
  let onSelect: (Int?) -> Void
  let onClose: () -> Void
  private let top: CGFloat = 51

  public init(rating: Int?, onSelect: @escaping (Int?) -> Void, onClose: @escaping () -> Void) {
    self.rating = rating
    self.onSelect = onSelect
    self.onClose = onClose
  }

  public var body: some View {
    ZStack(alignment: .topTrailing) {
      Color.black.opacity(0.18).padding(.top, top)
        .contentShape(Rectangle()).onTapGesture(perform: onClose)
        .accessibilityElement().accessibilityLabel("별점 선택 닫기")
        .accessibilityAddTraits(.isButton).accessibilityAction(.default, onClose)
      StarDropdown(rating: rating, onSelect: onSelect).padding(.top, top).padding(.trailing, 9)
    }
  }
}
