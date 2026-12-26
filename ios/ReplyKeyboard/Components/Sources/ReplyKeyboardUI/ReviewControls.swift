import SwiftUI

public struct Star: View {
  let selected: Bool
  let size: CGFloat
  public init(selected: Bool, size: CGFloat = 24) {
    self.selected = selected
    self.size = size
  }
  public var body: some View {
    if selected {
      KeyboardIcon.starOn.sized(size)
    } else {
      KeyboardIcon.starOff.tinted(size).foregroundColor(.emptyStar)
    }
  }
}

public struct StarButton: View {
  let rating: Int?
  let action: () -> Void
  public init(rating: Int?, action: @escaping () -> Void) {
    self.rating = rating
    self.action = action
  }
  public var body: some View {
    Button(action: action) {
      HStack(spacing: 2) {
        Star(selected: rating != nil, size: 18)
        Text(rating.map(String.init) ?? "별점").labelStyle(
          14, 600, rating == nil ? .secondaryInk : .ink)
      }.padding(.leading, 8).padding(.trailing, 10).frame(height: 36).panel()
    }.buttonStyle(KeyPressStyle()).accessibilityLabel("별점 선택")
      .accessibilityValue(rating.map { "\($0)점" } ?? "선택 안 함")
  }
}

public struct StarDropdown: View {
  let rating: Int?
  let rowHeight: CGFloat
  let select: (Int?) -> Void
  @GestureState private var dragY: CGFloat?

  public init(rating: Int?, rowHeight: CGFloat = 36, onSelect: @escaping (Int?) -> Void) {
    self.rating = rating
    self.rowHeight = rowHeight
    select = onSelect
  }

  /// 끌고 있는 높이에 해당하는 별점입니다. 초기화 칸은 nil, 드롭다운 밖은 기존 별점입니다.
  func rating(at y: CGFloat) -> Int? {
    let step = rowHeight + 4
    let end = 10 + step * 5
    switch y {
    case 0..<end: return min(5, Int(max(0, y - 10) / step) + 1)
    case end...(end + 33): return nil
    default: return rating
    }
  }

  public var body: some View {
    let shown = dragY == nil ? rating : rating(at: dragY ?? 0)
    VStack(spacing: 4) {
      ForEach(1...5, id: \.self) { value in
        Button {
          select(value)
        } label: {
          Star(selected: value <= (shown ?? 0), size: min(28, rowHeight - 4))
            .frame(width: 36, height: rowHeight).contentShape(Rectangle())
        }.accessibilityLabel("\(value)점")
          .accessibilityAddTraits(rating == value ? .isSelected : [])
      }
      Color.ink.opacity(0.1).frame(width: 28, height: 1)
      Button {
        select(nil)
      } label: {
        Text("초기화").labelStyle(12, 500, .secondaryInk)
      }
    }.buttonStyle(KeyPressStyle()).padding(10)
      .background(
        RoundedRectangle(cornerRadius: 14).fill(Color.dropdown)
          .shadow(color: .black.opacity(0.16), radius: 10, y: 6)
      )
      .contentShape(Rectangle())
      .highPriorityGesture(
        DragGesture()
          .updating($dragY) { value, y, _ in y = value.location.y }
          .onEnded { select(rating(at: $0.location.y)) })
  }
}

public struct ContextTag: View {
  let title: String
  let danger: Bool
  public init(_ title: String, danger: Bool = false) {
    self.title = title
    self.danger = danger
  }

  public var body: some View {
    Text(title).labelStyle(14, danger ? 600 : 500, Color(rgb: danger ? 0xE5484D : 0x56565B))
      .padding(.horizontal, 10).frame(height: 30)
      .panel(danger ? Color(rgb: 0xFDECEC) : .surface, radius: 8, shadow: 0)
  }
}

public struct UnderlinedLink: View {
  let title: String
  let action: () -> Void
  public init(_ title: String = "상황이 달라요", action: @escaping () -> Void) {
    self.title = title
    self.action = action
  }
  public var body: some View {
    Button(action: action) {
      Text(title).underline().labelStyle(14, 500, .secondaryInk)
        .padding(.horizontal, 6).frame(height: 30).contentShape(Rectangle())
    }.buttonStyle(KeyPressStyle())
  }
}
