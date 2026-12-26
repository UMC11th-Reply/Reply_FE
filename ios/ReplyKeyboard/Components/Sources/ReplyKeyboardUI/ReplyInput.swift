import SwiftUI

/// 호스트 앱에서 입력할 때 사용하는 필드입니다. 확장에서 외부 앱 입력을 대신하지 않습니다.
public struct ReplyInput: View {
  @Binding private var text: String
  @FocusState private var focused: Bool
  private let placeholder: String

  public init(text: Binding<String>, placeholder: String = "사장님, 답글을 입력해 주세요") {
    _text = text
    self.placeholder = placeholder
  }

  public var body: some View {
    TextField(placeholder, text: $text, prompt: Text(placeholder).foregroundColor(.hint))
      .textFieldStyle(.plain).focused($focused).tint(.violet)
      .font(Font(KeyboardType.font(15, 500))).foregroundColor(.primaryInk)
      .padding(.horizontal, focused ? 15 : 14).frame(height: focused ? 41 : 39)
      .background(RoundedRectangle(cornerRadius: 12).fill(Color.fog))
      .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(focused ? Color.violet : .clear))
      .padding(.horizontal, 16).padding(.vertical, 10).padding(.top, 1)
      .background(Color.white).overlay(alignment: .top) { Color.fog.frame(height: 1) }
  }
}
