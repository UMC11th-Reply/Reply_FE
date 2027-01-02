# ReplyKeyboardUI

[Keyboard_Components](https://www.figma.com/design/we8sGq1l2dR8IE7SFskhvs/Reply-UI-?node-id=15-26348)의 iOS 15 이상 SwiftUI 공통 UI입니다. UIKit 키보드 확장에서 `UIHostingController`로 표시할 수 있습니다.

## 미리보기

Xcode에서 이 폴더의 `Package.swift`를 열고 iPhone 시뮬레이터를 선택한 뒤 `Sources/KeyboardExamples/Gallery.swift`에서 Canvas를 켭니다. 별점을 누르면 점수 선택과 초기화가 가능하고, 붙여넣기는 예시 리뷰를 표시합니다. 카드 선택 결과는 위쪽 입력란에서 확인합니다. 한글 키는 조합 전 자모를 표시합니다.

호스트 앱의 내비게이션, 리뷰와 사진, 시스템 마이크와 홈 표시줄은 예시 타깃에만 있습니다. 실제 확장에 연결할 제품은 `ReplyKeyboardUI` 하나입니다. 저장소의 `assets/fonts`와 같은 Pretendard Variable과 OFL을 패키지 리소스에 포함했습니다.

## 연결 예시

```swift
import ReplyKeyboardUI
import SwiftUI

struct RatingBar: View {
    @Binding var rating: Int?
    @State private var expanded = false
    let review: String
    let paste: () -> Void

    var body: some View {
        VStack(alignment: .trailing) {
            HStack {
                ReviewPasteField(review: review, onPaste: paste)
                StarButton(rating: rating) { expanded.toggle() }
            }
            if expanded {
                StarDropdown(rating: rating) { value in
                    rating = value
                    expanded = false
                }
            }
        }
    }
}
```

- `ToolbarIconButton`, `CategoryTab`은 선택 여부를 전달하고 비활성화할 때 `.disabled(true)`를 적용합니다.
- `ConversionStatus`는 변환 중, 결과, 완료 상태를 표시합니다. `ConvertResultCard`의 `scroll`을 켜면 높이가 180pt로 제한되며 긴 내용에 스크롤 바가 표시됩니다.
- `GeneratingIndicator`, `SkeletonCard`, `ContextTag`, `UnderlinedLink`, `PhraseCard`, `StrategyCard`로 생성 중 상태, 상황 변경과 결과를 구성합니다. 경고는 `warning` 값이 있을 때만 표시됩니다.
- `KeyboardKeysView`는 한글·숫자·기호 자판의 터치를 받는 UIKit 뷰입니다. 여러 손가락 입력, 키 사이 터치, 길게 눌러 지우기를 처리하고 누른 키를 `onKey`로 전달합니다. 조합과 삽입은 확장 컨트롤러가 처리합니다. 키보드 전환 버튼은 `showsGlobe`로 켜고 `globe`에 시스템 동작을 연결합니다. 자판을 숨기는 화면에서는 `NextKeyboardButton`을 씁니다.
- `KoreanKeys`는 자판을 그리기만 합니다. `HangulComposer`는 두벌식 한글을 조합합니다.
- 자판의 배치는 iOS 27 기본 한국어 자판에서 잰 값으로 `KeyLayout`이 화면 폭에 맞춰 계산합니다. `KeyLayout.Screen`이 기기별 키 높이·줄 간격·여백을, `KeyGlyph`가 글자별 크기와 자리를 정합니다. 세로 방향에서 첫 줄 위의 여백만 Figma를 따라 툴바 버튼과 17pt 떨어집니다. 높이는 `KeyboardKeysView.keysHeight`로 얻습니다(iPhone 15 Pro 세로 217pt, 가로 172pt). 폭 390~413의 기종은 기본 자판의 맨 아랫줄이 확장 화면보다 4pt 아래까지 내려갑니다. 첫 줄은 기본 자판과 같은 자리에 두고, 모자란 4pt를 줄 간격(11 → 10.33pt)과 아랫줄 키 높이(43 → 41pt)에서 절반씩 줄입니다(`Screen.cut`). 이 기종에서는 셋째 줄과 아랫줄 사이의 터치도 기본 자판에서 잰 대로 나눠 스페이스가 틈을 거의 다 받습니다.
- 글자 키는 누르는 동안 위쪽에 확대 팝업을 보여 줍니다. 팝업은 `KeyboardKeysView`의 위쪽으로 넘쳐 그려지므로, 컨트롤러는 자판을 툴바보다 나중에 추가합니다. 첫 줄의 팝업은 메인 툴바(42pt) 위로 잘리지 않도록 높이를 줄입니다.
- 이모지 패널은 자판의 한 페이지입니다. `KeyboardKeysView.page`를 `.emoji`로 바꾸면 같은 높이 안에 이모지 목록과 카테고리 줄이 나타납니다. 고른 이모지는 글자 키처럼 `onKey`의 `.character`로 전달됩니다. 카테고리 이동은 패널 안에서 처리합니다. 피부색 선택, 검색, 최근 사용은 없습니다.
- 이모지 패널의 크기·간격·색은 iOS 기본 이모지 자판에서 잰 값입니다. 목록은 첫 줄이 로고와 붙지 않도록 툴바에서 4pt 떨어지고, 줄 간격은 남은 높이를 네 줄로 나눠 정하므로 기본 자판(54pt)보다 좁은 43.75pt입니다. 스크롤 막대는 시스템의 표준 표시를 기본 자판과 같은 자리에 둔 것입니다. 카테고리 아이콘 중 `category*.svg`는 SF Symbols에 비슷한 모양이 없어 직접 그렸고, 라이트와 다크의 모양이 다릅니다.
- 스페이스를 0.37초 누르고 있으면 커서 이동이 시작됩니다. `KeyboardKeysView`가 키 입력과 같은 터치 처리 안에서 시작과 끝을 정하고 `onCursorStart`와 `onCursorMove`로 손가락 위치를 알립니다. 터치가 취소되거나 화면이 바뀌어 끝나면 `onCursorCancel`을 불러 남은 이동을 버립니다. `CursorDrag`가 손가락 위치를 줄과 글자로 바꾸고, 실제 이동은 `CursorMover`가 합니다. 시간, 이동 비율, 색은 iOS 27 기본 자판에서 잰 값입니다. 기본 자판은 터치 한 번에 움직인 거리로 이동 비율을 정하므로, 60Hz 시뮬레이터에서 잰 값을 120Hz 터치에 맞춰 속도로 바꿔 씁니다. 확장은 입력창의 줄 위치를 알 수 없어, 앱이 알려 준 앞뒤 글을 화면 폭과 설정의 본문 크기로 나눠 줄을 어림합니다. 옆으로만 움직이면 줄 끝에서 멈추고, 한글 네 글자만큼 더 밀면 이어지는 줄로 넘어갑니다. 문단 중간부터 받은 글은 줄이 시작하는 자리를 모르므로, 지나오며 알게 된 앞글을 키보드가 열려 있는 동안만 메모리에 두고 다음 이동에 씁니다. 위아래로만 움직이면 가로 위치를 그대로 두고 옆줄의 가장 가까운 글자로 한 번에 옮깁니다. 아직 모르는 글로 갈 때는 거리를 글자 수로 어림하므로 처음에는 한두 글자 어긋날 수 있고, 줄바꿈 너머의 처음 보는 줄은 길이를 몰라 줄의 처음에 한 번 섭니다. 확장은 입력창의 글꼴을 알 수 없어, 메모의 제목처럼 글자 크기가 설정의 본문과 다르면 위아래로 옮길 때 가로 위치가 어긋납니다. 시작할 때의 진동은 전체 접근을 허용해야 납니다.
- `WordDeletion`은 지우기를 오래 누를 때 한 번에 지울 글자 수를 셉니다. iOS 기본 자판처럼 이모지 하나를 한 단어로 봅니다.
- 말투는 `ReplyTone` 한 곳에서 정의하고, 칩은 `ToneTabs`가 `CategoryTab`으로 구성합니다. `available`에 없는 말투는 비활성화되고, 화면보다 길면 옆으로 밀어 볼 수 있습니다.
- `MainToolbar`와 `ReviewToolbar`의 `notice`에 문구를 전달하면 안내를 표시합니다. 아직 연결하지 않은 버튼은 `ToolbarIconButton`의 `unavailable`로 흐리게 표시하고, 누르면 준비 중임을 안내합니다.
- `PhraseCategory`는 기본 문구의 상황 탭과 문구입니다. `defaults`는 초기 기본 문구이고, `saved`는 앱이 계정별로 저장한 문구 중 보여 줄 것을 고릅니다. 공유 저장소(App Group)를 연결하기 전까지 확장은 `defaults`만 보여 줍니다. 화면은 확장의 `PhraseListView`가 `CategoryTab`과 `PhraseCard`로 구성합니다.
- `ReplyInput`은 앱 내부 입력 필드입니다. 외부 앱의 답글은 확장 컨트롤러가 `textDocumentProxy`로 삽입합니다. 패키지는 클립보드, 네트워크, App Group에 접근하지 않습니다.

## 이모지 목록

`Resources/emoji.txt`는 Unicode의 `emoji-test.txt` 18.0에 있는 이모지를 iOS 27 기본 이모지 자판의 분류와 순서로 늘어놓은 목록입니다. 기본 자판에 없는 이모지는 유니코드 순서에서 가까운 이모지 옆에 둡니다. 한 줄이 한 카테고리이고, iOS 15.0 이후에 추가됐거나 지역에 따라 빠지는 이모지에는 `+`를 붙입니다. `+`가 붙은 이모지는 기기가 그릴 수 있을 때만 보여 줍니다. 새 버전은 [Unicode](https://www.unicode.org/Public/emoji/)에서 받아 `Scripts/make_emoji.py`로 새 이모지만 추가합니다. 라이선스는 `Resources/Unicode-LICENSE.txt`에 있습니다.

iOS는 그린 이모지를 글꼴 객체가 살아 있는 동안 보관합니다. 목록 전체를 넘기면 확장 메모리가 크게 늘어 `EmojiRenderer`가 글꼴을 따로 열고 주기적으로 새로 만듭니다. 이모지 칸을 `UILabel`이나 `Text`로 바꾸지 않습니다.

## 확인 방법

패키지 폴더에서 설치된 시뮬레이터 이름으로 실행합니다.

```sh
xcodebuild test -scheme ReplyKeyboardUI -destination 'platform=iOS Simulator,name=iPhone 18 Pro'
```

Xcode 테스트 보고서의 `testStaticPreview` 첨부에서 주요 컴포넌트의 렌더링을 확인할 수 있습니다.
