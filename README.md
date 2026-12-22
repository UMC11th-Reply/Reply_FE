# Reply FE

Flutter로 구성한 Reply iOS 앱입니다. 기준 브랜치는 `dev`입니다.

## 실행

macOS에서 Xcode와 [FVM](https://fvm.app/documentation/getting-started/overview)을 준비합니다. `.fvmrc`에 Flutter 3.47.3을 고정했습니다. Dart는 해당 Flutter SDK와 함께 설치됩니다.

```sh
fvm install
fvm flutter pub get
open -a Simulator
fvm flutter run
```

현재 iOS 최소 버전은 Flutter 템플릿의 15.0이며, 로컬 번들 ID는 `com.umc11th.reply.reply`입니다. 실기기 서명과 배포용 식별자는 Apple Developer 팀에서 따로 설정합니다.

## 앱 구조

- `lib/app` — go_router로 홈·마이 탭 구성
- `lib/ui/core` — Figma 디자인 시스템을 참고한 컬러, Pretendard, 버튼·입력·카드 테마
- `lib/ui/home`, `lib/ui/my` — 기능 작업을 붙일 홈과 마이의 초기 화면
- `flutter_riverpod`, `dio` — 기능별 상태와 API 연동에 사용할 패키지

Pretendard Variable 1.3.9는 [SIL Open Font License](assets/fonts/Pretendard-OFL.txt)에 따라 배포합니다.

## 키보드 PoC

Xcode의 `Runner` 타깃이 `ReplyKeyboard` 확장을 포함합니다. 실제 iPhone에 앱을 설치하려면 Xcode에서 `Runner`와 `ReplyKeyboard`에 같은 Apple Developer 팀을 설정합니다.

1. iPhone의 설정 → 일반 → 키보드 → 키보드 → 새로운 키보드 추가에서 **Reply 키보드**를 켭니다.
2. 메모 앱에서 지구본 버튼으로 Reply 키보드로 전환해 한글 입력·지우기·키보드 전환을 확인합니다.
3. 리뷰 예시를 복사합니다. Reply 키보드의 **전체 접근 허용**을 켠 상태에서 **리뷰 붙여넣기**를 누릅니다. **예시 답글 넣기**는 고정 응답을 커서 위치에 삽입합니다.

붙여넣기 버튼은 클립보드에 리뷰 텍스트가 있는지 확인합니다. PoC의 한글·숫자 키와 샘플 답글은 오프라인으로 동작하도록 구현했습니다. 실 AI 연동, App Group과 공유 인증은 후속 작업입니다.

## GitHub 작업

`dev`에서 `feat/<기능ID>-<작업명>` 브랜치를 만들고, PR 대상은 `dev`로 지정합니다. 작성자가 관련 기능 개발자 한 명에게 리뷰를 요청하며, 팀원 1인 승인·CodeRabbit 리뷰·CI를 확인한 뒤 머지합니다. CI는 `.fvmrc`와 같은 Flutter 버전에서 Dart 포맷과 정적 분석을 실행합니다.

`.coderabbit.yaml`은 CodeRabbit GitHub App이 저장소에 설치된 경우 한국어 자동 리뷰를 설정합니다. 실제 승인과 머지 차단은 GitHub Branch protection에서 구성합니다.
