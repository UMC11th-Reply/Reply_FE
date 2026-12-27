import ReplyKeyboardUI
import SwiftUI

struct HostNavigation: View {
  let onBack: () -> Void
  var body: some View {
    HStack(spacing: 8) {
      Button(action: onBack) { KeyboardIcon.back.sized(24) }.accessibilityLabel("뒤로가기")
      Text("리뷰 답글").labelStyle(18, 600, .primaryInk)
      Spacer()
    }.padding(.horizontal, 12).frame(height: 48).background(Color.white)
      .overlay(alignment: .bottom) { Color.fog.frame(height: 1) }
  }
}

struct HostReview: View {
  let text: String
  var showPhotos = true
  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      VStack(alignment: .leading, spacing: 4) {
        HStack(spacing: 6) {
          Text("한집배달").labelStyle(12, 600, Color(rgb: 0x2F80ED)).padding(.horizontal, 6)
            .padding(.vertical, 1).background(Color(rgb: 0xE8F3FF)).cornerRadius(4)
          Text("예시 고객").labelStyle(16, 600, .primaryInk)
        }
        HStack(spacing: 6) {
          HStack(spacing: 1) { ForEach(0..<5) { _ in KeyboardIcon.rating.sized(14) } }
          Text("2026년 6월 18일").labelStyle(12, 500, .hint)
        }
        Text("리뷰번호 0000000000000000").labelStyle(12, 500, .hint)
      }
      Text(text).labelStyle(14, 400, .primaryInk).fixedSize(horizontal: false, vertical: true)
      if showPhotos {
        HStack(spacing: 8) {
          ForEach(0..<2) { i in
            Image("sample\(i)", bundle: .module).resizable().frame(width: 88, height: 88)
          }
        }
      }
      VStack(alignment: .leading, spacing: 6) {
        Text("주문메뉴").labelStyle(12, 600, Color(rgb: 0x56565B))
        ScrollView(.horizontal, showsIndicators: false) {
          HStack(spacing: 6) {
            ForEach(["샌드위치", "아메리카노 Ice", "수제 요거트"], id: \.self) { item in
              Text(item).labelStyle(12, 500, Color(rgb: 0x56565B))
                .padding(.horizontal, 6).padding(.vertical, 2).background(Color.fog).cornerRadius(4)
            }
          }
        }
      }
    }.padding(.horizontal, 20).padding(.vertical, 16).background(Color.white)
  }
}

struct KeyboardGallery: View {
  @State private var rating: Int?
  @State private var shifted = false
  @State private var draft = ""
  @State private var page = KeyboardPage.korean
  @State private var review = ""
  @State private var picking = false
  @State private var selected = KeyboardIcon.generate
  private let sample = "샌드위치가 신선했어요. 다음에도 주문할게요!"
  var body: some View {
    ScrollView {
      VStack(spacing: 12) {
        HostNavigation {
          draft = ""
          review = ""
        }
        HostReview(text: sample)
        ReplyInput(text: $draft)
        controls.padding(.horizontal, 16)
        keys
        KeyboardIcon.logo.image.resizable().scaledToFit().frame(width: 150).padding().background(
          Color.violet)
      }
    }.background(Color(rgb: 0xDADADA))
  }

  private var controls: some View {
    VStack(spacing: 12) {
      HStack {
        ReviewPasteField(review: review) { review = sample }
        StarButton(rating: rating) { picking.toggle() }
      }
      if picking {
        StarDropdown(rating: rating) {
          rating = $0
          picking = false
        }
      }
      HStack {
        ForEach([KeyboardIcon.generate, .polish, .phrases], id: \.self) { icon in
          ToolbarIconButton(icon, label: icon.rawValue, selected: selected == icon) {
            selected = icon
          }
        }
        ToolbarIconButton(.refresh, label: "새로고침") { review = "" }
        ToolbarIconButton(.add, label: "추가") {}.disabled(true)
      }
      HStack {
        CategoryTab("칭찬", selected: true) {}
        CategoryTab("문의") {}
        CategoryTab("품절") {}.disabled(true)
      }
      PhraseCard("리뷰 감사합니다.") { draft = "리뷰 감사합니다." }
      HStack {
        ContextTag("불만", danger: true)
        ContextTag("배달")
        UnderlinedLink { review = "" }
      }
      GeneratingIndicator()
      SkeletonCard()
      StrategyCard("다음 주문에 서비스를 드릴게요.", warning: "보상 약속 표현이 있어요") {
        draft = "다음 주문에 서비스를 드릴게요."
      }
      ConversionStatus(.loading)
      ConversionStatus(.done("변환된 문장"))
      ConversionStatus(.complete)
      ConvertResultCard("바꾼 글") { draft = "바꾼 글" }
      let longText = String(repeating: "소중한 의견을 남겨 주셔서 감사합니다. ", count: 14)
      ConvertResultCard(longText, scroll: true) { draft = longText }
    }
  }

  private var keys: some View {
    VStack(spacing: 0) {
      KeysPreview(page: page, shifted: shifted) { event in
        switch event {
        case .shift: shifted.toggle()
        case .character(let key):
          draft.append(key)
          shifted = false
        case .delete: if !draft.isEmpty { draft.removeLast() }
        case .korean: page = .korean
        case .number: page = .number
        case .symbol: page = .symbol
        case .space: draft += " "
        case .enter: draft += "\n"
        case .emoji: page = .emoji
        case .nextKeyboard, .category: break
        }
      }.frame(height: 220)
      // 시스템 하단 영역은 미리보기에서만 표시합니다.
      ZStack(alignment: .bottom) {
        HStack {
          KeyboardIcon.globe.sized(40)
          Spacer()
          KeyboardIcon.mic.sized(40)
        }.padding(.horizontal, 22).padding(.bottom, 20)
        Capsule().frame(width: 138, height: 5).padding(.bottom, 8)
      }.frame(height: 71)
    }.frame(maxWidth: 390)
  }
}

private struct KeysPreview: UIViewRepresentable {
  let page: KeyboardPage
  let shifted: Bool
  let onKey: (KeyboardKey) -> Void

  func makeUIView(context: Context) -> KeyboardKeysView { KeyboardKeysView() }

  func updateUIView(_ view: KeyboardKeysView, context: Context) {
    view.page = page
    view.shifted = shifted
    view.onKey = { key, _ in onKey(key) }
  }
}

struct KeyboardGallery_Previews: PreviewProvider {
  static var previews: some View { KeyboardGallery() }
}
