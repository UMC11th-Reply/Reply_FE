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

### 디자인 시스템 미리보기

[디자인 시스템](https://www.figma.com/design/we8sGq1l2dR8IE7SFskhvs/Reply-UI-?node-id=53-32616)과 [공통 컴포넌트](https://www.figma.com/design/we8sGq1l2dR8IE7SFskhvs/Reply-UI-?node-id=53-32617)를 비교할 때는 시뮬레이터에서 별도 진입점을 실행합니다.

```sh
fvm flutter run --debug -t lib/dev/design_system_screen.dart
```

상단 메뉴나 세로 스크롤로 항목을 찾습니다. 버튼을 길게 눌러 색을 비교하고 입력·선택, 다이얼로그와 토스트를 직접 조작할 수 있습니다. 데이터 섹션에서 긴 문자열을 켜면 작은 화면의 줄바꿈과 말줄임을 확인할 수 있습니다.

`DesignSystemScreen`은 일반 앱 라우트에 등록하지 않습니다. Profile·Release에서는 위 진입점을 지정해도 일반 앱을 실행합니다. 미리보기를 종료하고 `fvm flutter run -t lib/main.dart`로 일반 앱을 다시 실행합니다.

## 앱 구조

```text
lib/
├── main.dart                 # 앱 진입점, Riverpod ProviderScope
├── app/                     # go_router, 홈·마이 공통 하단 탭
├── ui/
│   ├── core/                # 공통 위젯·테마
│   ├── onboarding/          # 스플래시·튜토리얼·키보드 설정 안내
│   ├── auth/                # 소셜 로그인·약관 동의
│   ├── settings/            # 설정·로그아웃·탈퇴
│   ├── template/            # 기본 문구 관리
│   ├── tone/                # 말투 학습
│   ├── store/               # 가게 정보·한 줄 공지
│   ├── usage/               # 사용량·광고 충전
│   ├── home/                # 홈·최근 답글·인앱 알림
│   ├── my/                  # 마이 첫 화면
│   ├── history/             # 답글 히스토리·상세
│   ├── report/              # 월별 리포트
│   └── feedback/            # 고객센터·의견·문의
├── domain/
│   └── models/              # 여러 계층이 함께 쓰는 앱 모델
├── data/
│   ├── repositories/        # 목데이터와 실 API의 교체 지점
│   └── services/            # Dio API 호출·로컬 저장소·iOS 연결
└── dev/                     # 디자인 시스템 미리보기
```

화면은 기능별로 관리합니다. 파일 분리가 필요한 기능은 `views/`와 `view_models/`를 둡니다. 데이터가 필요한 화면은 `View → ViewModel → Repository → Service` 순서로 호출합니다. ViewModel은 Riverpod으로 화면 상태를 관리하고, Repository는 앱 모델을 화면에 제공하며, Service는 외부 연결을 담당합니다.

`ios/Runner/`는 Flutter 앱 타깃입니다. Swift 키보드 확장은 PoC 이후 아래 구조로 발전시킬 계획입니다.

```text
ios/
├── Runner/                  # Flutter 앱
├── ReplyKeyboard/           # Swift 키보드 확장
│   ├── Views/               # 입력·후보·경고·한도 화면
│   ├── Hangul/              # 한글 자판과 조합
│   └── Network/             # 키보드의 서버 API 호출
└── Shared/                  # 앱과 키보드의 App Group·Keychain 공용 코드
```

Pretendard Variable 1.3.9는 [SIL Open Font License](assets/fonts/Pretendard-OFL.txt)에 따라 배포합니다.

## 키보드 PoC

Xcode의 `Runner` 타깃이 `ReplyKeyboard` 확장을 포함합니다. 실제 iPhone에 앱을 설치하려면 Xcode에서 `Runner`와 `ReplyKeyboard`에 같은 Apple Developer 팀을 설정합니다.

1. iPhone의 설정 → 일반 → 키보드 → 키보드 → 새로운 키보드 추가에서 **Reply 키보드**를 켭니다.
2. 메모 앱에서 지구본 버튼으로 Reply 키보드로 전환해 한글·이모지 입력, 지우기, 키보드 전환을 확인합니다.
3. 리뷰 예시를 복사합니다. Reply 키보드의 **전체 접근 허용**을 켠 상태에서 오른쪽 반짝이 버튼(**답글 자동 생성**)을 누른 뒤 리뷰 칸을 누릅니다.

리뷰 칸을 누르면 클립보드의 리뷰 텍스트를 가져와 표시합니다. 한글·숫자·기호 자판과 이모지는 전체 접근이나 네트워크 없이 동작합니다. 실 AI 연동, App Group과 공유 인증은 후속 작업입니다.

## 담당자와 AI 활용 기준

| 담당자 | 프론트 담당 | AI 활용 기본안 |
| --- | --- | --- |
| 손성원 | 앱 공통 구조·탭·온보딩·로그인·계정 설정 | Codex로 공통 구조와 CI 변경안을 검토하고 PR 검증 항목을 정리 |
| 박시현 | Swift 키보드·리뷰 붙여넣기·답글 삽입·기본 문구 | Codex로 Swift 코드 초안과 한글 조합·확장 상태 케이스 검토 |
| 김채연 | AI 답글 생성·상황·말투·정중 변환 화면 | ChatGPT로 합성 리뷰와 정상·실패·경고 응답 예시를 만들고 화면 상태를 점검 |
| 김상우 | 가게 정보·공지·사용량·광고·한도 안내 | Codex로 목 응답과 사용량·광고 보상 경계 사례를 점검 |
| 이승준 | 홈·알림·답글 기록·월별 리포트·고객센터 | ChatGPT로 Figma 상태별 인수 조건과 교차 QA 시나리오를 정리 |

공통으로 CodeRabbit의 한국어 리뷰를 참고하고, 작성자는 AI 결과를 직접 검토한 뒤 검증 결과를 PR에 남깁니다. AI로 검토할 때는 합성 리뷰와 테스트 데이터를 사용하고 실제 고객 리뷰, 인증정보, 서명 파일은 입력하지 않습니다.

## GitHub 작업

GitHub 이슈를 먼저 만들고, `dev`에서 `<유형>/<이슈번호>-<기능ID>-<작업명>` 브랜치를 분기합니다. 유형은 `feat`, `fix`, `docs`, `chore`, `refactor`를 사용합니다. 이슈 `#12`의 기능 ID가 `C104`라면 `fix/12-C104-reply-insert`로 작성합니다. 이슈 양식에 기능 ID가 없는 Refactor·Task·Document는 `공통`을 사용합니다. 예를 들어 `chore/7-공통-issue-branch-rule`입니다. PR 대상은 `dev`로 지정하고 제목은 `[Feature]`, `[Bug]`, `[Refactor]`, `[Task]`, `[Document]` 중 하나로 시작합니다.

Feature·Bug 이슈의 기능 ID에는 `NAV-1`이나 `KBD-03`처럼 공백 없는 대표 ID 하나를 입력합니다. 관련 ID가 더 있으면 이슈의 기능 설명이나 재현 방법에 적습니다. 기존 이슈에 `F101-0, F101, F102`처럼 ID가 여러 개 적혀 있으면, 브랜치 이름에는 그중 하나를 사용합니다.

작성자가 관련 기능 개발자 한 명에게 리뷰를 요청하며, 팀원 1인 승인·CodeRabbit 리뷰·CI를 확인한 뒤 머지합니다. CI는 `.fvmrc`와 같은 Flutter 버전에서 Dart 포맷과 정적 분석을 실행합니다.

`.coderabbit.yaml`은 CodeRabbit GitHub App이 저장소에 설치된 경우 한국어 자동 리뷰를 설정합니다. 실제 승인과 머지 차단은 GitHub Branch protection에서 구성합니다.

### 커밋 메시지

`<type>(<scope>): <변경 요약>` 형식을 사용합니다. `scope`는 범위를 표시할 때만 붙이며 `fe`, `kbd`, `ci`, `docs`를 사용합니다. 제목 한 줄에 변경 의도를 적고, 관련 이슈와 확인 내용은 PR에 남깁니다.

| `type` | 사용 시점 |
| --- | --- |
| `feat`, `fix` | 기능 추가, 버그 수정 |
| `refactor`, `style` | 동작 유지 구조 변경, 포맷 정리 |
| `docs`, `test` | 문서, 테스트 변경 |
| `build`, `ci`, `chore` | 빌드·의존성, 자동 검사, 기타 유지보수 |

예시 `feat(fe): 홈 알림 빈 화면 추가`, `fix(kbd): 한글 받침 삭제 수정`, `docs: 담당 화면과 실행 방법 정리`.

### 이슈와 Notion 작업 티켓 관리

1. **Feature · Bug · Refactor · Task · Document** 양식 중 하나에서 담당 파트에 **FE**(Flutter 앱) 또는 **KBD**(Swift 키보드 확장)를 선택합니다. 생성 후에는 이슈 본문의 `담당 파트`를 편집하면 `part:fe` 또는 `part:kbd` 라벨과 Notion 분류에 반영됩니다. 담당자 GitHub ID는 한 사람의 사용자명을 입력하면 생성 직후 Assignees를 자동으로 지정합니다. GitHub의 우회 경로로 만든 이슈나 지정에 실패한 이슈에는 보완 항목을 댓글로 안내합니다.
2. 열려 있는 이슈는 `status:todo` → `status:in-progress` → `status:review` 중 하나를 사용합니다. 새 상태 라벨을 붙이면 자동으로 이전 상태 라벨을 제거합니다. **작업 도메인**은 이슈 양식에서 고르거나 PR 템플릿에서 체크하면 같은 이름의 라벨이 자동으로 붙습니다.
3. PR 템플릿의 **변경 내용**, **관련 이슈**, **Figma**, **검증**을 모두 작성합니다. 관련 이슈에는 브랜치에 사용한 번호를 `Closes #12`처럼 한 줄로 적습니다. 머지하면 이슈가 자동으로 닫힙니다. 같은 이슈의 PR을 더 올릴 때만 `Refs #12`를 쓰고, 머지 후 QA에서 나온 문제는 새 이슈로 등록합니다. 화면 변경이 없으면 Figma에 `해당 없음`, 실행하지 못한 검증에는 사유를 적습니다. `issue-link` 검사는 PR 제목과 본문의 필수 항목, 브랜치의 이슈 번호와 기능 ID, 연결한 이슈의 필수 정보·담당자 1명을 확인합니다.

GitHub Actions가 생성된 이슈를 기존 팀 Notion `작업 티켓 관리` DB에 등록하고, `[Reply_FE#12]`로 시작하는 항목의 제목·상태·담당파트를 갱신합니다. 작성자, 담당자(GitHub 아이디), 유형(작업 유형)도 함께 채웁니다. 작업 일정(생성일~닫은 날), 관련 마일스톤(개발 단계), 원본 이슈도 자동으로 연결합니다. Notion의 **FE**, **KBD** 보기에서 파트별로 확인합니다. 시작 전 라벨은 `시작 전`, 작업·리뷰 중 라벨은 `진행 중`, 닫힌 이슈는 `완료`로 표시합니다. 업무 기록의 식별에 사용되는 제목 접두어는 수정하지 마세요.

처음 연결할 때 Notion 워크스페이스 관리자가 내부 연결에 `작업 티켓 관리` 조회·추가·수정 권한을 부여하고, 토큰을 이 레포의 Actions Secret `NOTION_TOKEN`으로 등록합니다. 연결 후 **Actions → Issue backlog → Run workflow**에서 기존 이슈 번호를 입력하거나, 정상 양식으로 이슈를 만들어 상태 변경을 확인합니다.
