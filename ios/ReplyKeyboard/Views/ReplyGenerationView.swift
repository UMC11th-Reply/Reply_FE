import ReplyKeyboardUI
import SwiftUI

struct ReplyGenerationView: View {
    let flow: ReplyGeneration
    let onBack: () -> Void
    let onTone: (ReplyTone) -> Void
    let onReady: (ReplyTone) -> Void
    let onInsert: (String) -> Void
    let onEdit: (ReplyGeneration.Edit) -> Void
    let configureGlobe: ((UIButton) -> Void)?
    var onNoticeHeight: (CGFloat) -> Void = { _ in }

    var body: some View {
        VStack(spacing: 0) {
            switch flow.phase {
            case .preparing(let tone):
                HStack(spacing: 8) {
                    back
                    tones(selected: tone)
                    Spacer(minLength: 0)
                }.toolbarPadding()
                VStack(alignment: .leading, spacing: 8) {
                    GeneratingIndicator(tone.progress)
                    ForEach(0..<flow.candidateCount, id: \.self) { _ in SkeletonCard() }
                }
                .padding(.top, 6).padding(.horizontal, 11)
                .frame(maxWidth: .infinity, minHeight: 0, maxHeight: .infinity, alignment: .topLeading)
                .clipped()
                .task(id: tone) {
                    do { try await Task.sleep(nanoseconds: 1_200_000_000) } catch { return }
                    guard !Task.isCancelled else { return }
                    onReady(tone)
                }
            case .results(let replies):
                if let selection = flow.editing {
                    SituationPicker(
                        original: flow.original, selection: selection,
                        update: { onEdit(.change($0)) }, cancel: { onEdit(.cancel) },
                        apply: flow.canApply ? { onEdit(.apply) } : nil
                    )
                } else {
                    resultsBar
                    if flow.showsKeys, let reply = replies.first {
                        ScrollView(showsIndicators: false) {
                            StrategyCard(reply, showsNotice: !flow.notices.isEmpty) { onInsert(reply) }
                                .background(
                                    GeometryReader { proxy in
                                        if !flow.notices.isEmpty {
                                            Color.clear
                                                .onAppear { onNoticeHeight(proxy.size.height) }
                                                .onChange(of: proxy.size.height, perform: onNoticeHeight)
                                        }
                                    })
                                .padding(.horizontal, 14)
                        }
                        .crispEdges().padding(.bottom, 8)
                    } else {
                        CardList {
                            ForEach(replies.indices, id: \.self) { index in
                                StrategyCard(replies[index], showsNotice: !flow.notices.isEmpty) {
                                    onInsert(replies[index])
                                }
                            }
                        }
                    }
                }
            }
            if let configureGlobe {
                InputModeButton(configure: configureGlobe)
                    .frame(width: 40, height: 40)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private var back: some View {
        ToolbarIconButton(.back, label: "뒤로가기", action: onBack)
    }

    private func tones(selected: ReplyTone) -> some View {
        HStack(spacing: 8) {
            ForEach(ReplyTone.allCases, id: \.self) { tone in
                CategoryTab(tone.rawValue, selected: tone == selected) {
                    if selected != tone { onTone(tone) }
                }
            }
        }
    }

    private var resultsBar: some View {
        HStack(spacing: 4) {
            back
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    Button { onEdit(.open) } label: {
                        ContextTag(flow.classification.situation.rawValue, danger: flow.classification.situation.isNegative)
                    }
                    ForEach(flow.classification.orderedReasons, id: \.self) { reason in
                        Button { onEdit(.open) } label: { ContextTag(reason.rawValue) }
                    }
                }.buttonStyle(.plain).fixedSize()
            }.crispEdges().frame(height: 36)
            UnderlinedLink { onEdit(.open) }.fixedSize()
            ToolbarIconButton(.refresh, label: "다시 생성") { onBack() }
        }.toolbarPadding()
    }

}

struct InputModeButton: UIViewRepresentable {
    let configure: (UIButton) -> Void

    func makeUIView(context: Context) -> UIButton {
        let button = UIButton(type: .system)
        button.setImage(UIImage(systemName: "globe"), for: .normal)
        button.tintColor = .label
        button.accessibilityLabel = "다음 키보드"
        configure(button)
        return button
    }

    func updateUIView(_ button: UIButton, context: Context) {}
}

extension View {
    func toolbarPadding() -> some View {
        padding(.horizontal, 14).padding(.top, 5).padding(.bottom, 6)
    }
}

/// 카드를 세로로 늘어놓고, 넘치면 스크롤 막대를 보여 줍니다.
struct CardList<Card: View>: View {
    @ViewBuilder let cards: Card
    @Namespace private var list
    @State private var content = CGRect.zero

    var body: some View {
        GeometryReader { proxy in
            ScrollView(showsIndicators: false) {
                VStack(spacing: 8) { cards }
                    .padding(.leading, 16).padding(.trailing, 18).padding(.vertical, 6)
                    .background(
                        GeometryReader { geometry in
                            Color.clear.preference(
                                key: CardBounds.self, value: geometry.frame(in: .named(list)))
                        })
            }.crispEdges().coordinateSpace(name: list)
                .onPreferenceChange(CardBounds.self) { content = $0 }
                .overlay(alignment: .trailing) {
                    if content.height > proxy.size.height {
                        KeyboardScrollBar(
                            visibleFraction: proxy.size.height / content.height,
                            progress: -content.minY / (content.height - proxy.size.height)
                        )
                        .padding(.trailing, 6).padding(.vertical, 6)
                    }
                }
        }
    }
}

private struct CardBounds: PreferenceKey {
    static let defaultValue = CGRect.zero
    static func reduce(value: inout CGRect, nextValue: () -> CGRect) {
        // 값을 보내지 않은 카드의 기본값이 목록의 크기를 덮어쓰지 않게 합니다.
        let next = nextValue()
        if next != .zero { value = next }
    }
}
