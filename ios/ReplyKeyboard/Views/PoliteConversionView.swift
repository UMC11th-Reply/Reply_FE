import ReplyKeyboardUI
import SwiftUI

struct PoliteConversionView: View {
    let flow: PoliteConversion
    let showsGlobe: Bool
    let onBack: () -> Void
    let onRefresh: () -> Void
    let onReady: (String) -> Void
    let onApply: () -> Void
    let configureGlobe: (UIButton) -> Void
    let onHeight: (CGFloat) -> Void

    var body: some View {
        VStack(spacing: 0) {
            HStack(alignment: .top, spacing: 8) {
                ToolbarIconButton(.back, label: "뒤로가기", action: onBack)
                switch flow.phase {
                case .loading:
                    ConversionStatus(.loading)
                        .task {
                            do {
                                let result = try await PoliteConversion.mockResult(index: flow.example)
                                try Task.checkCancellation()
                                onReady(result)
                            } catch {
                                if !Task.isCancelled { onBack() }
                            }
                        }
                case .result(let text):
                    if flow.longResult != nil {
                        ConversionStatus(.complete)
                    } else {
                        Button(action: onApply) {
                            ConversionStatus(.done(text))
                        }.buttonStyle(.plain)
                    }
                case .idle: EmptyView()
                }
                ToolbarIconButton(.refresh, label: "다시 변환", action: onRefresh)
                    .disabled(flow.phase == .loading)
            }
            .padding(.horizontal, 14).padding(.vertical, 9)
            .fixedSize(horizontal: false, vertical: true)
            .background(GeometryReader { geometry in
                Color.clear.preference(key: ToolbarHeight.self, value: geometry.size.height)
            })
            if let result = flow.longResult {
                VStack(spacing: 0) {
                    ConvertResultCard(result, scroll: true, fitsContent: true, action: onApply)
                        .id(result)
                    Spacer(minLength: 0)
                    Text("눌러서 답글창에 입력해 주세요")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(Color(white: 0.45))
                        .frame(height: 18).padding(.bottom, 3)
                }
                .padding(.top, 4).padding(.horizontal, 16).frame(height: 220)
                if showsGlobe {
                    InputModeButton(configure: configureGlobe)
                        .frame(width: 40, height: 40)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .onPreferenceChange(ToolbarHeight.self) { value in
            if value > 0 { onHeight(value) }
        }
    }
}

private struct ToolbarHeight: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
}
