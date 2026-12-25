# D108 인앱 알림 API 및 ERD 협의안

[FE #19](https://github.com/UMC11th-Reply/Reply_FE/issues/19) · [화면설계서](https://www.figma.com/design/we8sGq1l2dR8IE7SFskhvs/Reply-UI-?node-id=13-13535) · [알림 있음](https://www.figma.com/design/we8sGq1l2dR8IE7SFskhvs/Reply-UI-?node-id=13-12687) · [알림 없음](https://www.figma.com/design/we8sGq1l2dR8IE7SFskhvs/Reply-UI-?node-id=13-12919)

현재는 합성 데이터만 사용한다. 같은 앱 세션에서 시트를 다시 열어도 읽음이 유지되며 재시작 시 초기화된다. OS 푸시와 G103 설정은 제외한다.

## 확정된 표시 정책

- 한국 시간(KST) 기준으로 지난달 같은 날짜의 00시부터 현재 시각까지 표시한다. 지난달에 같은 날짜가 없으면 지난달 말일 00시를 포함한다. 3월 31일 기준으로 평년에는 2월 28일, 윤년에는 2월 29일부터 표시한다.
- 7일은 그룹을 나누는 기준이다. 전체 목록을 최신순으로 정렬하고 항목이 없는 그룹은 제목도 숨긴다. 조회에 성공하고 표시할 항목이 하나도 없을 때만 빈 상태를 표시한다.
- 표시 기간을 지난 기록은 저장소에서 삭제하지 않는다. 오래된 알림도 개별 읽음과 대상 이동을 지원한다.
- 알림 유무와 관계없이 화면 높이의 `591/844`로 열고 상단 안전 영역까지 확장한다. 핸들과 헤더를 고정하고 목록만 스크롤한다.

## 현재 적용한 그룹 경계와 임시 읽음 정책

12월 25일을 예로 든다. `NotificationWindow.previousDays`에서 7일 경계를 변경할 수 있다.

| 그룹 | KST 달력 날짜 | 12월 25일 기준 |
| --- | --- | --- |
| 오늘 | 오늘 00시부터 현재까지 | 12월 25일 |
| 이전 7일 | 어제부터 7일 전까지 | 12월 18~24일 |
| 오래된 알림 | 8일 전부터 한 달 전까지 한 그룹 | 11월 25일~12월 17일 |

배지와 모두 읽음의 범위는 별도 확정 전까지 같은 표시 기간을 사용한다. 오래된 알림에만 미읽음이 있어도 배지를 표시한다. 모두 읽음은 스크롤 위치와 관계없이 기간 내 모든 미읽음에 적용하며 이미 읽은 시각과 기간 밖 기록은 보존한다.

## 이동과 예외

- 종의 배지는 `NotificationBadge`, 탭은 `showNotificationSheet`로 연결한다. 단건 읽음 성공 후 시트를 닫고 아래 콜백을 한 번 호출한다. 읽은 항목은 재요청 없이 이동한다. 대상이 없으면 안내하고, 읽음 실패 시 기존 상태를 유지해 다시 누를 수 있다.

| 합성 유형 코드 | 이동 대상 | 홈 연결 |
| --- | --- | --- |
| monthlyReport | 해당 연월 리포트 상세 | `onOpenReport(DateTime(year, month))`로 #18에 전달 |
| adReward, monthlyRefill | 홈 남은 AI 답글 카드 | `onShowUsage`로 카드를 화면에 표시 |
| noticeExpired | 가게 공지 편집 | `onNoticeEdit` 호출 |

유형 코드, 충전·부족·소진 알림 조건과 미연결 안내 문구는 협의 대상이다.

## 요청과 응답

[Reply_BE 공통 구현](https://github.com/UMC11th-Reply/Reply_BE/tree/03cea77f5cc8b8cc294df52f791fa183d1e97b8f/src/main/java/com/umc/reply/global)의 `ApiResponse<T>`와 공통 예외 처리를 따른다. 아래는 상대 경로와 데이터 계약 제안이다. Swagger의 v1 표기와 별개로 `/api/v1` 접두사 적용 여부는 BE와 확인한다. 회원과 가게 접근 권한은 서버에서 검증한다.

| 요청 예시 | 요청 본문 | 성공 시 data |
| --- | --- | --- |
| `GET /notifications` | 없음 | KST 기준 최근 1개월의 발생 시각 내림차순 배열, 없으면 빈 배열 |
| `PATCH /notifications/report/read` | 없음 | 읽은 시각 |
| `PATCH /notifications/read-all` | `{"notificationIds":["report","reward"]}` | 일괄 읽은 시각 |

목록 응답 예시

```json
{
  "success": true,
  "code": "SUCCESS",
  "message": "요청에 성공했습니다.",
  "data": [{
    "id": "report",
    "type": "monthlyReport",
    "title": "11월 리포트가 도착했어요",
    "description": "한 달 동안 받은 칭찬과 아쉬운 점을 확인해 보세요",
    "occurredAt": "2026-12-25T03:00:00Z",
    "readAt": null,
    "reportMonth": "2026-11"
  }]
}
```

단건과 전체 읽음 성공 예시

```json
{"success":true,"code":"SUCCESS","message":"요청에 성공했습니다.","data":{"readAt":"2026-12-25T03:01:00Z"}}
```

현재 일괄 요청 예시의 ID는 세 그룹 전체에서 수집한 미읽음 대상이다. 서버에서도 회원·가게와 표시 기간을 확인하도록 제안한다. 읽음 처리는 멱등으로 제안한다. 기존 읽은 시각은 보존하고 일괄 요청은 대상 ID를 검증한 후 한 트랜잭션으로 처리한다. 페이징 도입 시 전체 범위와 새 알림 유입 시점, 서버 집계 방식은 다시 합의한다.

대상이 없는 경우(404)와 잘못된 요청(400) 예시

```json
{"success":false,"code":"COMMON_NOT_FOUND","message":"요청한 대상을 찾을 수 없습니다.","data":null}
```

```json
{"success":false,"code":"COMMON_INVALID_INPUT","message":"입력값이 올바르지 않습니다.","data":null}
```

## PostgreSQL ERD 초안

회원과 가게가 각각 여러 `notification`을 가진다. FK의 자료형은 실제 참조 키와 맞춘다.

| 열 | 제안 |
| --- | --- |
| id | PK, 앱에 문자열로 전달 |
| member_id, store_id | 수신 회원과 가게 FK |
| type | varchar, 알림 유형 |
| title, description | text, 제목과 설명 |
| occurred_at, read_at | timestamptz, 발생과 읽은 시각. 읽기 전에는 read_at이 NULL |
| target | jsonb, 유형별 이동 정보. 리포트는 reportMonth를 포함 |
| dedup_key | varchar, 같은 이벤트의 중복 지급 안내 방지 |

조회 시 KST 달력 기준 시작일 자정을 UTC 시각으로 변환해 `occurred_at >= :start AND occurred_at <= :now` 조건을 적용한다. 예를 들어 12월 25일 조회의 시작 시각은 11월 24일 15시 UTC다. 배지와 모두 읽음은 현재 이 조건에 `read_at IS NULL`을 추가한다. 보존 기간과 삭제 정책은 별도 협의한다.

조회 인덱스 후보는 `(member_id, store_id, occurred_at DESC, id DESC)`, 중복 방지 제약 후보는 `UNIQUE (member_id, store_id, dedup_key)`다. 실제 도메인 키, 가게가 없는 회원 처리와 대상 유효성 검증은 협의한다.
