import SwiftUI

/// 답글의 말투입니다. 종류와 순서는 앱의 말투 관리(`lib/domain/models/reply_tone.dart`), 서버의 `Tone`과 같습니다.
public enum ReplyTone: CaseIterable {
  case friendly, polite, simple, cheerful, personal

  public var title: String {
    switch self {
    case .friendly: return "친근함"
    case .polite: return "정중함"
    case .simple: return "담백함"
    case .cheerful: return "유쾌함"
    case .personal: return "내 말투"
    }
  }

  public var progress: String {
    switch self {
    case .friendly: return "친근한 답글 준비 중..."
    case .polite: return "정중한 답글 준비 중..."
    case .simple: return "담백한 답글 준비 중..."
    case .cheerful: return "유쾌한 답글 준비 중..."
    case .personal: return "내 말투 답글 준비 중..."
    }
  }

  /// 고를 수 있는 말투입니다. [내 말투]를 쓸 수 있는지는 키보드가 따로 판단하지 않고 받은 값을 따릅니다.
  public static func available(personalAvailable: Bool) -> [ReplyTone] {
    allCases.filter { $0 != .personal || personalAvailable }
  }
}

/// 말투 칩을 한 줄로 보여 줍니다. 화면보다 길면 옆으로 밀어 볼 수 있습니다.
public struct ToneTabs: View {
  let selected: ReplyTone?
  let available: [ReplyTone]
  let spacing: CGFloat
  let leading: CGFloat
  let onTone: (ReplyTone) -> Void

  /// - Parameter leading: 첫 칩 앞의 여백입니다. 칩의 그림자가 잘리지 않게 스크롤 안쪽에 둡니다.
  public init(
    selected: ReplyTone? = nil, available: [ReplyTone], spacing: CGFloat, leading: CGFloat,
    onTone: @escaping (ReplyTone) -> Void
  ) {
    self.selected = selected
    self.available = available
    self.spacing = spacing
    self.leading = leading
    self.onTone = onTone
  }

  public var body: some View {
    ScrollViewReader { scroll in
      ScrollView(.horizontal, showsIndicators: false) {
        HStack(spacing: spacing) {
          ForEach(ReplyTone.allCases, id: \.self) { tone in
            // 비활성 칩도 밀어서 볼 수 있도록 스크롤이 아니라 칩만 비활성화합니다.
            CategoryTab(tone.title, selected: tone == selected) { onTone(tone) }
              .disabled(!available.contains(tone))
              // 끝까지 밀었을 때의 여백입니다. 마지막 칩에 두어 `scrollTo`로 옮겨도 화면 끝에 붙지 않습니다.
              .padding(.trailing, tone == ReplyTone.allCases.last ? 14 : 0)
          }
        }.padding(.leading, leading).padding(.vertical, 5)
      }
      // 칩의 그림자가 잘리지 않게 위아래로 5pt 넓힌 만큼 자리는 줄입니다.
      .crispEdges().frame(height: 46).padding(.vertical, -5)
      .onAppear { if let selected { scroll.scrollTo(selected) } }
      .onChange(of: selected) { tone in
        if let tone { withAnimation { scroll.scrollTo(tone) } }
      }
    }
  }
}
