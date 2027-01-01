import SwiftUI

/// `unavailable`에 이유를 넣으면 흐리게 보이지만 누를 수 있어, 누른 사람에게 이유를 알려 줄 수 있습니다.
public struct ToolbarIconButton: View {
  let icon: KeyboardIcon
  let label: String
  let selected: Bool
  let unavailable: String?
  let action: () -> Void
  @Environment(\.isEnabled) private var enabled

  public init(
    _ icon: KeyboardIcon, label: String, selected: Bool = false, unavailable: String? = nil,
    action: @escaping () -> Void
  ) {
    self.icon = icon
    self.label = label
    self.selected = selected
    self.unavailable = unavailable
    self.action = action
  }

  public var body: some View {
    Button(action: action) {
      icon.tinted(22).foregroundColor(.ink).opacity(enabled && unavailable == nil ? 1 : 0.3)
        .frame(width: 36, height: 36)
        .panel(
          selected && enabled ? Color(rgb: 0xE7E2FE) : .surface, shadow: selected ? 0 : 0.1, blur: 2
        )
    }.buttonStyle(KeyPressStyle()).accessibilityLabel(label)
      .accessibilityValue(unavailable ?? "")
      .accessibilityAddTraits(selected ? .isSelected : [])
  }
}

/// 키보드를 열면 처음 보이는 툴바입니다. 연결되지 않은 기능은 `onNotice`로 안내합니다.
public struct MainToolbar: View {
  let notice: String?
  let onGenerate: () -> Void
  let onPhrases: (() -> Void)?
  let onConvert: (() -> Void)?
  let conversionUnavailable: String?
  let onNotice: (String) -> Void

  public init(
    notice: String?, onGenerate: @escaping () -> Void, onPhrases: (() -> Void)? = nil,
    onConvert: (() -> Void)? = nil, conversionUnavailable: String? = nil,
    onNotice: @escaping (String) -> Void
  ) {
    self.notice = notice
    self.onGenerate = onGenerate
    self.onPhrases = onPhrases
    self.onConvert = onConvert
    self.conversionUnavailable = conversionUnavailable
    self.onNotice = onNotice
  }

  public var body: some View {
    HStack(spacing: 8) {
      KeyboardIcon.logo.image.resizable().frame(width: 38, height: 36.84)
        .accessibilityLabel("Reply")
      Spacer(minLength: 0)
      ToolbarIconButton(.generate, label: "답글 자동 생성", action: onGenerate)
      ToolbarIconButton(.phrases, label: "기본 문구", unavailable: onPhrases == nil ? "준비 중" : nil) {
        if let onPhrases { onPhrases(); return }
        onNotice("기본 문구는 준비 중이에요")
      }
      ToolbarIconButton(
        .polish, label: "AI 자동 변환", unavailable: onConvert == nil ? "준비 중" : conversionUnavailable
      ) {
        if let conversionUnavailable { onNotice(conversionUnavailable); return }
        if let onConvert { onConvert(); return }
        onNotice("AI 자동 변환은 준비 중이에요")
      }
    }.padding(.horizontal, 14).padding(.top, 5).padding(.bottom, 1)
      .overlay(alignment: .bottom) { NoticeToast(notice) }
  }
}

/// 툴바 아래쪽에 잠깐 보이는 안내입니다. 뒤쪽 버튼과 자판 입력을 막지 않습니다.
public struct NoticeToast: View {
  let message: String?
  @Environment(\.colorScheme) private var colorScheme
  public init(_ message: String?) { self.message = message }

  public var body: some View {
    if let message {
      Text(message).lineLimit(2).labelStyle(14, 500, .white).multilineTextAlignment(.center)
        .padding(.horizontal, 18).padding(.vertical, 8)
        .background(RoundedRectangle(cornerRadius: 12).fill(Color.solid))
        // 다크에서는 뒤쪽의 흰 아이콘과 글자가 비치면 안내 글자가 흐려져 불투명하게 둡니다.
        .opacity(colorScheme == .dark ? 1 : 0.92).allowsHitTesting(false)
        // 두 줄 안내는 Figma처럼 자판 첫 줄에 걸치게 내려 말투 버튼을 덜 가립니다.
        .offset(y: message.contains("\n") ? 45 : 0)
    }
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
        .panel(active ? .violet : .surface, shadow: active ? 0 : 0.15)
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
      ScrollView(.horizontal, showsIndicators: false) {
        Text(text.components(separatedBy: .newlines).joined(separator: " "))
          .labelStyle(14, 400).lineLimit(1).fixedSize()
      }
      .crispEdges()
      .fixedSize(horizontal: false, vertical: true)
      .padding(.horizontal, 14).padding(.vertical, 8).panel(shadow: 0.10)
    case .loading: message("변환하고 있어요...").panel(.lavender, shadow: 0)
    case .complete: message("변환 완료!")
    }
  }

  private func message(_ text: String) -> some View {
    HStack(spacing: 6) {
      KeyboardIcon.generate.image.renderingMode(.template).resizable()
        .frame(width: 16, height: 16).foregroundColor(.accentInk).accessibilityHidden(true)
      Text(text).labelStyle(14, 500, .accentInk)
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
    if review.isEmpty {
      Button(action: action) {
        field(.ink) {
          Text("리뷰를 꾹 눌러 복사한 뒤 눌러 주세요").lineLimit(1).labelStyle(14, 400, .hint)
            .minimumScaleFactor(0.8)
        }
      }.buttonStyle(KeyPressStyle()).accessibilityLabel("리뷰 붙여넣기")
        .accessibilityValue("비어 있음")
    } else {
      // Button 안에서는 스크롤과 탭이 겹쳐 탭 제스처로 받습니다.
      field(.accent) {
        ScrollView(.horizontal, showsIndicators: false) {
          Text(review.components(separatedBy: .newlines).joined(separator: " "))
            .lineLimit(1).labelStyle(14, 400).fixedSize()
        }.id(review).crispEdges()
      }.onTapGesture(perform: action)
        .accessibilityElement(children: .ignore).accessibilityLabel("리뷰 붙여넣기")
        .accessibilityValue(review).accessibilityAddTraits(.isButton)
        .accessibilityAction(.default, action)
    }
  }

  private func field<Content: View>(_ tint: Color, @ViewBuilder content: () -> Content)
    -> some View
  {
    HStack(spacing: 6) {
      KeyboardIcon.paste.image.renderingMode(.template).resizable()
        .frame(width: 18, height: 18).foregroundColor(tint)
      content().frame(maxWidth: .infinity, alignment: .leading)
    }.padding(.leading, 10).padding(.trailing, 12).frame(height: 36).panel()
  }
}

extension View {
  /// iOS 26부터 ScrollView 가장자리에 붙는 흐림 효과가 한 줄 글자를 가려서 끕니다.
  @ViewBuilder public func crispEdges() -> some View {
    if #available(iOS 26.0, *) { scrollEdgeEffectHidden() } else { self }
  }
}
