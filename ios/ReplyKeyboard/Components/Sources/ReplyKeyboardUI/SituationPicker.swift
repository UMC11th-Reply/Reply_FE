import SwiftUI

public struct ReviewClassification: Equatable {
  public enum Situation: String, CaseIterable {
    case praise = "칭찬", partial = "부분 불만", serious = "심각한 불만", request = "요구", abusive = "악성"

    public var isNegative: Bool { self != .praise && self != .request }
  }

  public enum Reason: String, CaseIterable {
    case taste = "맛", quantity = "양", packaging = "포장", delivery = "배달", delay = "대기 지연"
    case missing = "누락", hygiene = "위생", price = "가격", service = "응대"
  }

  public var situation: Situation
  public private(set) var reasons: Set<Reason>
  public var orderedReasons: [Reason] { Reason.allCases.filter(reasons.contains) }

  public init(_ situation: Situation, reason: Reason? = nil) {
    self.situation = situation
    reasons = reason.map { [$0] } ?? []
  }

  public func canToggle(_ reason: Reason) -> Bool {
    reasons.contains(reason) || reasons.count < 2
  }

  public mutating func toggle(_ reason: Reason) {
    guard canToggle(reason) else { return }
    if reasons.remove(reason) == nil { reasons.insert(reason) }
  }
}

public struct SituationPicker: View {
  let original: ReviewClassification
  let selection: ReviewClassification
  let update: (ReviewClassification) -> Void
  let cancel: () -> Void
  let apply: () -> Void

  public init(
    original: ReviewClassification, selection: ReviewClassification,
    update: @escaping (ReviewClassification) -> Void, cancel: @escaping () -> Void,
    apply: @escaping () -> Void
  ) {
    self.original = original
    self.selection = selection
    self.update = update
    self.cancel = cancel
    self.apply = apply
  }

  public var body: some View {
    VStack(spacing: 0) {
      ZStack {
        Text("어떤 상황인가요?").labelStyle(16, 600)
        HStack {
          ToolbarIconButton(.back, label: "뒤로가기", action: cancel)
          Spacer()
          if selection != original {
            ToolbarIconButton(.refresh, label: "처음 판단으로 초기화") { update(original) }
          }
        }
      }.padding(.horizontal, 14).padding(.top, 9)
      GeometryReader { proxy in
        ScrollView(showsIndicators: false) {
          VStack(alignment: .leading, spacing: 8) {
            Text("상황").labelStyle(12, 500, .secondaryInk)
            chips(ReviewClassification.Situation.allCases, width: proxy.size.width - 32) { item in
              CategoryTab(item.rawValue, selected: item == selection.situation) {
                var next = selection
                next.situation = item
                update(next)
              }
            }
            Text("세부 원인 (최대 2개)").labelStyle(12, 500, .secondaryInk).padding(.top, 12)
            chips(ReviewClassification.Reason.allCases, width: proxy.size.width - 32) { item in
              CategoryTab(item.rawValue, selected: selection.reasons.contains(item)) {
                var next = selection
                next.toggle(item)
                update(next)
              }.disabled(!selection.canToggle(item))
            }
          }
          .frame(maxWidth: .infinity, alignment: .leading)
          .padding(.horizontal, 16).padding(.top, 12).padding(.bottom, 8)
        }.crispEdges()
      }
      if selection != original {
        Button(action: apply) {
          Text("다시 생성하기").labelStyle(16, 600, .white)
            .frame(maxWidth: .infinity).frame(height: 44)
            .panel(.primaryInk, radius: 14, shadow: 0)
        }.buttonStyle(KeyPressStyle()).padding(.horizontal, 16).padding(.top, 8)
      }
    }
  }

  // iOS 15에서도 선택 전후 칩의 줄 위치가 바뀌지 않도록 굵은 글자 폭으로 배치합니다.
  private func chips<Item: RawRepresentable & Hashable, Chip: View>(
    _ items: [Item], width: CGFloat, @ViewBuilder chip: @escaping (Item) -> Chip
  ) -> some View where Item.RawValue == String {
    let font = KeyboardType.font(14, 600)
    var rows: [[Item]] = [[]]
    var used: CGFloat = 0
    for item in items {
      let size = ceil((item.rawValue as NSString).size(withAttributes: [.font: font]).width) + 28
      if used > 0 && used + size > width {
        rows.append([])
        used = 0
      }
      rows[rows.count - 1].append(item)
      used += size + 6
    }
    return VStack(alignment: .leading, spacing: 6) {
      ForEach(rows.indices, id: \.self) { index in
        HStack(spacing: 6) { ForEach(rows[index], id: \.self, content: chip) }
      }
    }
  }
}
