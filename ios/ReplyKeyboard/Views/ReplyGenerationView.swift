import ReplyKeyboardUI
import SwiftUI

struct ReplyGenerationView: View {
    let flow: ReplyGeneration
    let onBack: () -> Void
    let onTone: (ReplyTone) -> Void
    let onReady: (ReplyTone) -> Void
    let onInsert: (String) -> Void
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
                    ForEach(0..<flow.example.count, id: \.self) { _ in SkeletonCard() }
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
                    ReplyCandidates(replies: replies, showsNotice: !flow.notices.isEmpty, onInsert: onInsert)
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
        HStack(spacing: 8) {
            back
            HStack(spacing: 8) {
                ContextTag(flow.example.situation, danger: flow.example == .complaint)
                ContextTag(flow.example.reason)
                // C102에서 상황 선택 화면을 연결합니다.
                UnderlinedLink {}.disabled(true)
            }
            .buttonStyle(.plain)
            .lineLimit(1)
            .minimumScaleFactor(0.75)
            .frame(maxWidth: .infinity, alignment: .leading)
            ToolbarIconButton(.refresh, label: "다시 생성") { onBack() }
        }.toolbarPadding()
    }

}

private struct InputModeButton: UIViewRepresentable {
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
    fileprivate func toolbarPadding() -> some View {
        padding(.horizontal, 14).padding(.top, 5).padding(.bottom, 6)
    }
}

private struct ReplyCandidates: View {
    let replies: [String]
    let showsNotice: Bool
    let onInsert: (String) -> Void
    @Namespace private var list
    @State private var content = CGRect.zero

    var body: some View {
        GeometryReader { proxy in
            ScrollView(showsIndicators: false) {
                VStack(spacing: 8) {
                    ForEach(replies.indices, id: \.self) { index in
                        StrategyCard(replies[index], showsNotice: showsNotice) { onInsert(replies[index]) }
                    }
                }.padding(.leading, 16).padding(.trailing, 18).padding(.vertical, 6)
                    .background(
                        GeometryReader { geometry in
                            Color.clear.preference(
                                key: CandidateBounds.self, value: geometry.frame(in: .named(list)))
                        })
            }.coordinateSpace(name: list)
                .onPreferenceChange(CandidateBounds.self) { content = $0 }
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

private struct CandidateBounds: PreferenceKey {
    static let defaultValue = CGRect.zero
    static func reduce(value: inout CGRect, nextValue: () -> CGRect) { value = nextValue() }
}
