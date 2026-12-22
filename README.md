# Reply FE

Flutter로 구성한 Reply iOS 앱입니다. `main`은 기준 브랜치, `dev`는 작업을 모으는 GitHub 기본 브랜치입니다.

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

## GitHub 작업

`dev`에서 `feat/<기능ID>-<작업명>` 브랜치를 만들고, PR 대상은 `dev`로 지정합니다. 작성자가 관련 기능 개발자 한 명에게 리뷰를 요청하며, 팀원 1인 승인·CodeRabbit 리뷰·CI를 확인한 뒤 머지합니다. CI는 `.fvmrc`와 같은 Flutter 버전에서 Dart 포맷과 정적 분석을 실행합니다.

`.coderabbit.yaml`은 CodeRabbit GitHub App이 저장소에 설치된 경우 한국어 자동 리뷰를 설정합니다. 실제 승인과 머지 차단은 GitHub Branch protection에서 구성합니다.

### 이슈와 Notion backlog

1. **Reply 개발 이슈** 양식에서 담당 파트에 **FE**(Flutter 앱) 또는 **KBD**(Swift 키보드 확장)를 선택합니다. 생성 후에는 이슈 본문의 `담당 파트`를 편집하면 `part:fe` 또는 `part:kbd` 라벨과 Notion 분류에 반영됩니다. 담당자 GitHub ID는 한 사람의 사용자명을 입력하면 생성 직후 Assignees를 자동으로 지정합니다. GitHub의 우회 경로로 만든 이슈나 지정에 실패한 이슈에는 보완 항목을 댓글로 안내합니다.
2. 열려 있는 이슈는 `status:todo` → `status:in-progress` → `status:review` 중 하나를 사용합니다. 새 상태 라벨을 붙이면 자동으로 이전 상태 라벨을 제거합니다.
3. PR 본문에 `Closes #12`처럼 실제 이슈 번호를 한 줄로 적습니다. 머지 뒤에도 QA가 남으면 `Refs #12`를 쓰고 QA 완료 후 이슈를 닫습니다. 연결한 이슈에 필수 항목이나 담당자가 빠지면 PR 검사 `issue-link`가 실패합니다. 머지를 막으려면 GitHub에서 이 검사를 필수 체크로 지정해야 합니다.

GitHub Actions가 생성된 이슈를 기존 팀 Notion `backlog` DB에 등록하고, `[Reply_FE#12]`로 시작하는 항목의 제목·상태·담당파트를 갱신합니다. Notion의 **FE**, **KBD** 보기에서 파트별로 확인합니다. 시작 전 라벨은 `시작 전`, 작업·리뷰 중 라벨은 `진행 중`, 닫힌 이슈는 `완료`로 표시합니다. 업무 기록의 식별에 사용되는 제목 접두어는 수정하지 마세요.

처음 연결할 때 Notion 워크스페이스 관리자가 내부 연결에 `backlog` 조회·추가·수정 권한을 부여하고, 토큰을 이 레포의 Actions Secret `NOTION_TOKEN`으로 등록합니다. 연결 후 **Actions → Issue backlog → Run workflow**에서 기존 이슈 번호를 입력하거나, 정상 양식으로 이슈를 만들어 상태 변경을 확인합니다.
