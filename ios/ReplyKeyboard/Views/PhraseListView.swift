import ReplyKeyboardUI
import SwiftUI

/// 자판 자리에 상황 탭과 기본 문구를 보여 줍니다. 열 때마다 첫 탭부터 시작합니다.
struct PhraseListView: View {
    let categories: [PhraseCategory]
    let notice: String?
    let onBack: () -> Void
    let onInsert: (String) -> Void
    let onNotice: (String) -> Void
    let configureGlobe: ((UIButton) -> Void)?
    @State private var selected = 0

    private var phrases: [String] {
        categories.indices.contains(selected) ? categories[selected].phrases : []
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                ToolbarIconButton(.back, label: "뒤로가기", action: onBack)
                tabs
                // 확장에서 앱을 여는 방법이 정해지면 앱의 기본 문구 관리(G105)로 연결합니다.
                ToolbarIconButton(.add, label: "기본 문구 추가", unavailable: "준비 중") {
                    onNotice("기본 문구 추가는 준비 중이에요")
                }
            }.toolbarPadding()
            CardList {
                ForEach(phrases.indices, id: \.self) { index in
                    PhraseCard(phrases[index]) { onInsert(phrases[index]) }
                }
            }
            .id(selected) // 탭을 바꾸면 목록을 맨 위부터 보여 줍니다.
            .overlay(alignment: .bottom) { NoticeToast(notice).padding(.bottom, 8) }
            if let configureGlobe {
                InputModeButton(configure: configureGlobe)
                    .frame(width: 40, height: 40)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }

    private var tabs: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 6) {
                ForEach(categories.indices, id: \.self) { index in
                    CategoryTab(categories[index].name, selected: index == selected) { selected = index }
                }
            }.padding(.horizontal, 2).padding(.vertical, 5)
        }
        // 탭의 그림자가 잘리지 않게 위아래로 5pt 넓힌 만큼 자리는 줄입니다.
        .crispEdges().frame(height: 46).padding(.vertical, -5)
    }
}
