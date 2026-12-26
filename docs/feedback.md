# G104 고객센터 및 의견·문의 협의안

[FE #20](https://github.com/UMC11th-Reply/Reply_FE/issues/20) 앱 화면 단계에서는 한 앱 세션에만 유지되는 합성 데이터와 로컬 사진 미리보기를 쓴다. 서버 전송, 영구 저장, 운영자 답변 처리는 후속 범위다.

## 기준과 결정할 사항

[화면설계서 3~9](https://www.figma.com/design/we8sGq1l2dR8IE7SFskhvs/?node-id=15-19882)와 이슈의 공통 조건은 제목 40자, 본문 2,000자, 버그 사진 최대 3장, 최신순 목록, 미답변 영역 숨김이다. 공백뿐인 필수 입력은 거절한다. 입력 길이는 조합 완료 후 사용자 인식 문자 단위로 센다. BE의 문자열 길이 검사도 이모지와 결합 문자를 포함해 같은 기준으로 협의한다.

| API 유형 후보 | 필수값 | 선택값 |
| --- | --- | --- |
| INQUIRY 문의 | title, body | 없음 |
| BUG 버그 신고 | reproduction (YES, NO, UNKNOWN), body | title, images |
| SUGGESTION 기능 제안 | body | title |
| AWKWARD 답글이 어색해요 | reason (STIFF, INCORRECT, LONG, MISSING_STORE, OTHER) | title, body |
| PRAISE 칭찬 | body | title |

- 공통으로 type을 받는다. BUG만 앱 버전과 기기·OS 표시값을 부가한다. 현재는 합성값이다. 기기 고유 식별자와 사진 위치는 제외한다.
- PM 확인 전 일반 문의는 설계서와 #20을 따라 제목과 본문을 모두 요구한다. Notion G104는 일반 문의·제안·칭찬에 본문 2,000자 조건만 명시하며 제목 조건을 별도로 적지 않았다. 사유는 하나만 고르며 기타도 설명 없이 보낼 수 있다. 선택 필드의 빈 문자열은 서버 계약에서 null로 정규화하는 안이다.
- 임시 표시 순서는 제목 → 본문 첫 줄 → 선택 사유다. 상세는 존재하는 값만 한 번씩 표시한다. 사유만 있으면 목록과 상세 모두 해당 사유를 쓴다. 내 문의 건수는 모든 상태의 합이다. 성공 시 고객센터로 돌아가 토스트를 표시한다.
- 재현 여부의 초기값은 미선택으로 두고 명시적 선택을 받는다. 방금 캡처와 +는 현재 동일한 시스템 사진 선택기를 연다. 명세의 직전 캡처 바로 붙이기는 보류한다. 자동 탐색, 보관함 추가 권한, 형식·용량 제한과 오류·빈 화면 문구는 PM 확인이 필요하다.
- Text Area는 구성요소 설명의 160 대신 네 상태와 화면 인스턴스의 228을 기준으로 한다. 글자 확대 시 높이를 늘린다. 예시 목록의 날짜 배치보다 최신순 규칙을 우선한다.

## API 초안

[Reply_BE dev 03cea77의 공통 응답](https://github.com/UMC11th-Reply/Reply_BE/blob/03cea77f5cc8b8cc294df52f791fa183d1e97b8f/src/main/java/com/umc/reply/global/response/ApiResponse.java)과 [공통 예외 처리](https://github.com/UMC11th-Reply/Reply_BE/blob/03cea77f5cc8b8cc294df52f791fa183d1e97b8f/src/main/java/com/umc/reply/global/exception/GlobalExceptionHandler.java)를 따른다. 클라이언트는 code로 분기한다. 경로, 도메인 필드, 상태 전이와 페이지 방식은 협의 대상이다. 시간은 오프셋 포함 ISO 8601로 교환하고 앱에서 현지 시각으로 표시한다.

모든 요청은 인증된 회원 기준이다. 요청 본문으로 소유자를 받지 않는다. 목록, 상세, 이미지 발급·조회 모두 소유권을 확인한다. 미인증은 401 COMMON_UNAUTHORIZED, 권한 부족은 403 COMMON_FORBIDDEN, 존재하지 않는 리소스는 404 COMMON_NOT_FOUND다. 타 회원 문의의 존재 노출을 막기 위해 상세는 본인 범위에서 조회하고 미일치 시 404를 제안한다.

### POST /feedbacks/images/presigned-url

버그 신고의 사진 한 장마다 업로드 주소를 요청한다. 아래 예시의 URL은 동작하지 않는 합성값이다.

~~~json
{"contentType":"image/png","sizeBytes":125000}
~~~
~~~json
{"success":true,"code":"SUCCESS","message":"요청에 성공했습니다.","data":{"imageKey":"tmp/img-1","uploadUrl":"https://upload.invalid/example","expiresAt":"2026-12-20T10:10:00+09:00"}}
~~~

지원하지 않는 미디어 타입의 예시 (415)

~~~json
{"success":false,"code":"COMMON_UNSUPPORTED_MEDIA_TYPE","message":"지원하지 않는 데이터 형식입니다.","data":null}
~~~

선택 → 위치 등 메타데이터 제거 → 형식·크기 확인 → 주소 발급 → 지정된 Content-Type으로 PUT → 성공한 키와 순서만 등록한다. 만료 시 해당 파일만 재발급한다. 서버에서 회원별 발급 기록, 실제 파일 형식·크기, 업로드 완료, 중복 키와 순번, 3장 제한을 다시 검사한다. 원본 파일명, 서명 URL, 입력 본문은 로그에 남기지 않는다.

### POST /feedbacks

동일 전송의 재시도에는 같은 Idempotency-Key를 사용한다. 새 작성 또는 입력 변경 시 새 키를 쓴다. 회원과 키의 유일성을 DB에서 보장하고 트랜잭션 안에서 문의와 이미지를 연결한다. 같은 키와 같은 요청은 기존 결과를 돌려준다. 다른 본문에 같은 키를 쓴 경우의 충돌 응답 코드와 키 보존 기간은 BE와 합의한다. FE 목에서는 전송 중 중복 탭을 막고 실패 시 입력과 요청 키를 유지한다. 같은 작성 화면에서 변경 없이 재시도하면 이미 저장된 건은 다시 추가하지 않는다. 목의 요청 키는 세션 내 식별에만 쓰며 실제 키 발급 방식과 서버의 중복 방지는 별도 협의한다.

~~~json
{"type":"BUG","title":null,"body":"설정 화면이 다시 열려요.","reproduction":"YES","reason":null,"appVersion":"0.1.0","device":"iPhone 16 · iOS 18.6","images":[{"imageKey":"tmp/img-1","position":1}]}
~~~
~~~json
{"success":true,"code":"SUCCESS","message":"요청에 성공했습니다.","data":{"feedbackId":42,"status":"RECEIVED","createdAt":"2026-12-20T10:05:00+09:00"}}
~~~

필드 검증 실패 예시 (400). 공통 핸들러는 필드별 첫 오류를 data에 담는다. 파싱 오류나 파라미터 오류에서는 data가 null일 수 있다.

~~~json
{"success":false,"code":"COMMON_INVALID_INPUT","message":"입력값이 올바르지 않습니다.","data":{"body":"내용을 입력해 주세요."}}
~~~

### GET /feedbacks

첫 요청은 GET /feedbacks?size=20, 다음 요청부터 cursor를 추가하는 안이다. createdAt과 feedbackId 내림차순으로 조회한다. totalCount는 페이지와 무관한 본인 전체 건수다. RECEIVED 접수됨, ANSWERED 답변 완료, APPLIED 반영 완료를 구분한다.

~~~json
{"success":true,"code":"SUCCESS","message":"요청에 성공했습니다.","data":{"totalCount":1,"items":[{"feedbackId":41,"type":"AWKWARD","status":"RECEIVED","title":null,"summary":"말투가 딱딱해요","createdAt":"2026-12-19T09:00:00+09:00"}],"nextCursor":null}}
~~~
~~~json
{"success":false,"code":"COMMON_UNAUTHORIZED","message":"로그인이 필요합니다.","data":null}
~~~

### GET /feedbacks/{feedbackId}

GET /feedbacks/41의 사유 단독 접수 예시다. 답변이 있으면 answer는 text와 answeredAt을 가진 객체다. 사진은 position 순으로 반환하고 인증 후에만 제한 시간 동안 볼 수 있게 한다.

~~~json
{"success":true,"code":"SUCCESS","message":"요청에 성공했습니다.","data":{"feedbackId":41,"type":"AWKWARD","status":"RECEIVED","title":null,"body":null,"reason":"STIFF","reproduction":null,"appVersion":null,"device":null,"images":[],"createdAt":"2026-12-19T09:00:00+09:00","answer":null}}
~~~
~~~json
{"success":false,"code":"COMMON_NOT_FOUND","message":"요청한 대상을 찾을 수 없습니다.","data":null}
~~~

## ERD 후보

~~~mermaid
erDiagram
    member ||--o{ feedback : submits
    feedback ||--o{ feedback_image : attaches
    feedback {
        bigint id PK
        bigint member_id FK
        varchar idempotency_key
        varchar type
        varchar status
        varchar title
        text body
        varchar reproduction
        varchar reason
        varchar app_version
        varchar device
        text answer
        timestamp answered_at
        timestamp created_at
        timestamp updated_at
    }
    feedback_image {
        bigint id PK
        bigint feedback_id FK
        varchar object_key UK
        smallint position
        varchar content_type
        bigint size_bytes
        timestamp created_at
    }
~~~

- 실제 회원 테이블명과 PK 타입은 BE 결정에 맞춘다. feedback은 (member_id, idempotency_key) 유일, (member_id, created_at, id) 조회 인덱스를 제안한다. title, body, reproduction, reason, app_version, device는 nullable이며 유형별 검증을 적용한다. 답변 1개를 가정해 answer와 answered_at을 함께 채우거나 둘 다 null로 둔다.
- feedback_image는 (feedback_id, position) 유일, position 1~3, object_key 유일로 제한한다. 사진 바이너리나 만료되는 URL은 DB에 저장하지 않는다.
- 비공개 저장소, 임시 객체 만료·취소·등록 실패 시 정리, 문의 삭제 및 탈퇴 시 원본·썸네일·백업 파기 시점, 보관 기간, 운영자 조회 권한과 삭제 실패 재처리 방식을 출시 전 협의한다.
