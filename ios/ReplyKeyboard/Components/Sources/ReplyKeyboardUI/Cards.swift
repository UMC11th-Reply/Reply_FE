import SwiftUI

public struct PhraseCard: View {
  let text: String
  let action: () -> Void
  public init(_ text: String, action: @escaping () -> Void) {
    self.text = text
    self.action = action
  }
  public var body: some View {
    Button(action: action) {
      Text(text).labelStyle(15).frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 14).padding(.vertical, 11).panel()
    }.buttonStyle(KeyPressStyle())
  }
}

public struct StrategyCard: View {
  let text: String
  let warning: String?
  let showsNotice: Bool
  let action: () -> Void

  public init(
    _ text: String, warning: String? = nil, showsNotice: Bool = false, action: @escaping () -> Void
  ) {
    self.text = text
    self.warning = warning
    self.showsNotice = showsNotice
    self.action = action
  }

  public var body: some View {
    Button(action: action) {
      VStack(alignment: .leading, spacing: 4) {
        Text(text).labelStyle(15)
        if let warning, !warning.isEmpty {
          Text(warning).labelStyle(12, 600, Color(rgb: 0xF59E0B))
        }
        if showsNotice {
          Text("공지 포함").labelStyle(12, 600, .accentInk)
        }
      }.frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 14).padding(.vertical, 12).panel()
    }.buttonStyle(KeyPressStyle())
  }
}

public struct GeneratingIndicator: View {
  let message: String
  public init(_ message: String = "정중한 답글 준비 중...") { self.message = message }
  public var body: some View {
    HStack(spacing: 6) {
      KeyboardIcon.polish.image.renderingMode(.template).resizable()
        .frame(width: 18, height: 18).foregroundColor(.accent).accessibilityHidden(true)
      Text(message).labelStyle(15, 500, .accent)
    }.padding(.vertical, 6)
  }
}

public struct SkeletonCard: View {
  public init() {}
  public var body: some View {
    VStack(alignment: .leading, spacing: 8) {
      Capsule().fill(Color.skeleton).frame(height: 12)
      GeometryReader { proxy in
        Capsule().fill(Color.skeleton).frame(width: proxy.size.width * 0.62)
      }.frame(height: 12)
    }.padding(14).panel().accessibilityHidden(true)
  }
}

public struct KeyboardScrollBar: View {
  let fraction: CGFloat
  let progress: CGFloat

  public init(visibleFraction: CGFloat, progress: CGFloat) {
    fraction = min(1, max(0, visibleFraction))
    self.progress = min(1, max(0, progress))
  }

  public var body: some View {
    GeometryReader { proxy in
      let height = proxy.size.height
      let thumb = min(height, max(12, height * fraction))
      Capsule().fill(Color.surface.opacity(0.55)).overlay(alignment: .top) {
        Capsule().fill(Color.hint).frame(height: thumb)
          .offset(y: (height - thumb) * progress)
      }
    }.frame(width: 4).allowsHitTesting(false).accessibilityHidden(true)
  }
}

private struct ContentFrame: PreferenceKey {
  static let defaultValue = CGRect.zero
  static func reduce(value: inout CGRect, nextValue: () -> CGRect) { value = nextValue() }
}

private struct ResultStyle: ButtonStyle {
  func makeBody(configuration: Configuration) -> some View {
    configuration.label.background(configuration.isPressed ? Color.lavender : .clear)
  }
}

public struct ConvertResultCard: View {
  let text: String
  let scroll: Bool
  let fitsContent: Bool
  let action: () -> Void
  @State private var content = CGRect.zero
  @Namespace private var space
  private let maxHeight: CGFloat = 180
  private var height: CGFloat {
    guard fitsContent, content.height > 0 else { return maxHeight }
    return min(content.height, maxHeight)
  }

  public init(
    _ text: String, scroll: Bool = false, fitsContent: Bool = false, action: @escaping () -> Void
  ) {
    self.text = text
    self.scroll = scroll
    self.fitsContent = fitsContent
    self.action = action
  }

  private var card: some View {
    Button(action: action) {
      Text(text).labelStyle(16, 400, .resultInk)
        .fixedSize(horizontal: false, vertical: true)
        .padding(16).padding(.trailing, scroll && (!fitsContent || content.height > maxHeight) ? 12 : 0)
        .frame(maxWidth: .infinity, minHeight: scroll && !fitsContent ? maxHeight : 56, alignment: .topLeading)
        .contentShape(Rectangle())
    }.buttonStyle(ResultStyle())
  }

  public var body: some View {
    Group {
      if scroll {
        ScrollView(showsIndicators: false) {
          card.background(
            GeometryReader { proxy in
              Color.clear.preference(key: ContentFrame.self, value: proxy.frame(in: .named(space)))
            })
        }.coordinateSpace(name: space).frame(height: height)
          .onPreferenceChange(ContentFrame.self) { content = $0 }
          .overlay(alignment: .trailing) {
            if content.height > height {
              KeyboardScrollBar(
                visibleFraction: height / content.height,
                progress: -content.minY / (content.height - height)
              )
              .padding(8)
            }
          }
      } else {
        card
      }
    }.background(Color.surface).clipShape(RoundedRectangle(cornerRadius: 14))
  }
}
