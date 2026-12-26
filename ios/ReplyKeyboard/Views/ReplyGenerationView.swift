import ReplyKeyboardUI
import SwiftUI

struct ReplyGenerationView: View {
    @State private var flow: ReplyGeneration
    @State private var shifted = false
    let onBack: () -> Void
    let onInsert: (String) -> Void
    let onKey: (KeyboardKey) -> Void
    let onHeight: (CGFloat) -> Void
    let onGenerate: () -> Void
    let showsGlobe: Bool

    init(
        example: ReviewExample, tone: ReplyTone, showsGlobe: Bool = false,
        onBack: @escaping () -> Void, onInsert: @escaping (String) -> Void,
        onKey: @escaping (KeyboardKey) -> Void, onHeight: @escaping (CGFloat) -> Void,
        onGenerate: @escaping () -> Void
    ) {
        _flow = State(initialValue: ReplyGeneration(example, tone: tone))
        self.showsGlobe = showsGlobe
        self.onBack = onBack
        self.onInsert = onInsert
        self.onKey = onKey
        self.onHeight = onHeight
        self.onGenerate = onGenerate
    }

    private var panelHeight: CGFloat {
        switch flow.phase {
        case .editing: return 274
        case .preparing: return 270
        case .results: return flow.example == .praise ? 349 : 270
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 0) {
                switch flow.phase {
                case .editing:
                    editingBar
                    keys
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
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .clipped()
                    .task(id: tone) {
                        do { try await Task.sleep(nanoseconds: 1_200_000_000) } catch { return }
                        guard !Task.isCancelled else { return }
                        flow.finish(tone)
                    }
                case .results(let replies):
                    resultsBar
                    if flow.example == .praise, let reply = replies.first {
                        ScrollView(showsIndicators: false) {
                            StrategyCard(reply) { select(reply) }
                        }.frame(height: 70)
                            .padding(.horizontal, 14).padding(.bottom, 8)
                        keys
                    } else {
                        ReplyCandidates(replies: replies, onInsert: select)
                    }
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: panelHeight, alignment: .top)

            if showsGlobe {
                NextKeyboardButton { onKey(.nextKeyboard) }
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .background(Color(red: 210 / 255, green: 211 / 255, blue: 216 / 255))
        .onAppear { onHeight(panelHeight + (showsGlobe ? 40 : 0)) }
        .onChange(of: panelHeight) { height in onHeight(height + (showsGlobe ? 40 : 0)) }
    }

    private var back: some View {
        ToolbarIconButton(.back, label: "뒤로가기", action: onBack)
    }

    private func tones(selected: ReplyTone) -> some View {
        HStack(spacing: 8) {
            ForEach(ReplyTone.allCases, id: \.self) { tone in
                CategoryTab(tone.rawValue, selected: tone == selected) {
                    if selected != tone { flow.generate(tone) }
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

    private func select(_ reply: String) {
        guard let text = flow.select(reply) else { return }
        shifted = false
        onInsert(text)
    }

    private var editingBar: some View {
        HStack(spacing: 8) {
            KeyboardIcon.logo.sized(37)
            Spacer()
            ToolbarIconButton(.generate, label: "답글 자동 생성", action: onGenerate)
            // C107, C110 연결 전까지 비활성화합니다.
            ToolbarIconButton(.phrases, label: "기본 문구") {}.disabled(true)
            ToolbarIconButton(.polish, label: "AI 정중 변환") {}.disabled(true)
        }
        .padding(.horizontal, 14)
        .frame(height: 54)
    }

    private var keys: some View {
        KoreanKeys(shifted: shifted) { key in
            if key == .shift {
                shifted.toggle()
                return
            }
            if case .character = key { shifted = false }
            onKey(key)
        }.frame(maxWidth: 370).padding(.horizontal, 10)
    }
}

extension View {
    fileprivate func toolbarPadding() -> some View {
        padding(.horizontal, 14).padding(.top, 9).padding(.bottom, 6)
    }
}

private struct ReplyCandidates: View {
    let replies: [String]
    let onInsert: (String) -> Void
    @Namespace private var list
    @State private var content = CGRect.zero

    var body: some View {
        GeometryReader { proxy in
            ScrollView(showsIndicators: false) {
                VStack(spacing: 8) {
                    ForEach(replies.indices, id: \.self) { index in
                        StrategyCard(replies[index]) { onInsert(replies[index]) }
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
