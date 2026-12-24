import SwiftUI

public struct ToolbarIconButton: View {
  let icon: KeyboardIcon
  let label: String
  let selected: Bool
  let action: () -> Void
  @Environment(\.isEnabled) private var enabled

  public init(
    _ icon: KeyboardIcon, label: String, selected: Bool = false, action: @escaping () -> Void
  ) {
    self.icon = icon
    self.label = label
    self.selected = selected
    self.action = action
  }

  public var body: some View {
    Button(action: action) {
      icon.sized(22).opacity(enabled ? 1 : 0.3)
        .frame(width: 36, height: 36)
        .panel(
          selected && enabled ? Color(rgb: 0xE7E2FE) : .white, shadow: selected ? 0 : 0.1, blur: 2)
    }.buttonStyle(KeyPressStyle()).accessibilityLabel(label)
      .accessibilityAddTraits(selected ? .isSelected : [])
  }
}

public struct CategoryTab: View {
  let title: String
  let selected: Bool
  let action: () -> Void
  @Environment(\.isEnabled) private var enabled

  public init(_ title: String, selected: Bool = false, action: @escaping () -> Void) {
    self.title = title
    self.selected = selected
    self.action = action
  }

  public var body: some View {
    let active = selected && enabled
    Button(action: action) {
      Text(title).lineLimit(1).labelStyle(14, active ? 600 : 500, active ? .white : .ink)
        .padding(.horizontal, 14).frame(height: 36)
        .panel(active ? .violet : .white, shadow: active ? 0 : 0.15)
    }.buttonStyle(KeyPressStyle()).opacity(enabled ? 1 : 0.4)
      .accessibilityAddTraits(selected ? .isSelected : [])
  }
}

public struct ConversionStatus: View {
  public enum Phase {
    case loading
    case done(String)
    case complete
  }
  let phase: Phase
  public init(_ phase: Phase) { self.phase = phase }

  public var body: some View {
    switch phase {
    case .done(let text):
      Text(text).lineLimit(1).labelStyle(14, 400)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 14).padding(.vertical, 8).panel(shadow: 0.10)
    case .loading: message("변환하고 있어요...").panel(.lavender, shadow: 0)
    case .complete: message("변환 완료!")
    }
  }

  private func message(_ text: String) -> some View {
    HStack(spacing: 6) {
      KeyboardIcon.generate.image.renderingMode(.template).resizable()
        .frame(width: 16, height: 16).foregroundColor(.violet).accessibilityHidden(true)
      Text(text).labelStyle(14, 500, .violet)
    }.padding(.vertical, 9).frame(maxWidth: .infinity)
  }
}

public struct ReviewPasteField: View {
  let review: String
  let action: () -> Void

  public init(review: String, onPaste: @escaping () -> Void) {
    self.review = review
    action = onPaste
  }

  public var body: some View {
    Button(action: action) {
      HStack(spacing: 6) {
        KeyboardIcon.paste.image.renderingMode(.template).resizable()
          .frame(width: 18, height: 18).foregroundColor(review.isEmpty ? .ink : .violet)
        Text(review.isEmpty ? "리뷰를 꾹 눌러 복사한 뒤 눌러 주세요" : review)
          .lineLimit(1).labelStyle(14, 400, review.isEmpty ? .hint : .ink)
          .frame(maxWidth: .infinity, alignment: .leading)
      }.padding(.leading, 10).padding(.trailing, 12).frame(height: 36).panel()
    }.buttonStyle(KeyPressStyle()).accessibilityLabel("리뷰 붙여넣기")
      .accessibilityValue(review.isEmpty ? "비어 있음" : "리뷰 붙여넣음")
  }
}
