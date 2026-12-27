# D108 인앱 알림 API 및 ERD 협의안

[FE #19](https://github.com/UMC11th-Reply/Reply_FE/issues/19) · [화면설계서](https://www.figma.com/design/we8sGq1l2dR8IE7SFskhvs/Reply-UI-?node-id=13-13535) · [알림 있음](https://www.figma.com/design/we8sGq1l2dR8IE7SFskhvs/Reply-UI-?node-id=13-12687) · [알림 없음](https://www.figma.com/design/we8sGq1l2dR8IE7SFskhvs/Reply-UI-?node-id=634-15482) · [전체 확장](https://www.figma.com/design/we8sGq1l2dR8IE7SFskhvs/Reply-UI-?node-id=634-15860)

현재는 합성 데이터만 사용한다. 같은 앱 세션에서 시트를 다시 열어도 읽음이 유지되며 재시작 시 초기화된다. OS 푸시와 G103 설정은 제외한다.

## 확정된 표시 정책

- 한국 시간(KST) 기준으로 지난달 같은 날짜의 00시부터 현재 시각까지 표시한다. 지난달에 같은 날짜가 없으면 지난달 말일 00시를 포함한다. 3월 31일 기준으로 평년에는 2월 28일, 윤년에는 2월 29일부터 표시한다.
- 7일은 그룹을 나누는 기준이다. 전체 목록을 최신순으로 정렬하고 항목이 없는 그룹은 제목도 숨긴다. 조회에 성공하고 표시할 항목이 하나도 없을 때만 빈 상태를 표시한다.
- 표시 기간을 지난 기록은 저장소에서 삭제하지 않는다. 오래된 알림도 개별 읽음과 대상 이동을 지원한다.
- 알림 유무와 관계없이 화면 높이의 `591/844`로 열고 전체 화면까지 확장한다. 전체 화면은 상태 표시줄까지 흰 배경을 채우고 안전 영역 아래에 뒤로가기와 가운데 제목, 모두 읽음을 표시한다. 헤더를 고정하고 목록만 스크롤한다. 전체 화면에서 뒤로가기를 누르면 시트를 닫고 홈으로 돌아간다. 헤더나 목록 맨 위에서 아래로 드래그하면 기본 높이로 축소한다.

## 최근 7일과 읽음 처리

홈 미읽음 배지와 모두 읽음은 **오늘을 포함한 최근 7개 KST 달력 날짜**를 공유한다. 시작 시각은 6일 전 00시이고 현재 시각까지 양쪽 경계를 포함한다. `NotificationWindow.recentDays`로 그룹과 읽음 대상의 경계를 함께 관리한다.

| Figma 그룹명 | KST 달력 날짜 | 12월 25일 기준 | 미읽음 배지·모두 읽음 대상 |
| --- | --- | --- | --- |
| 오늘 | 오늘 00시부터 현재까지 | 12월 25일 | 포함 |
| 이전 7일 | 어제부터 6일 전까지 | 12월 19~24일 | 포함 |
| 오래된 알림 | 7일 전부터 한 달 전까지 | 11월 25일~12월 18일 | 제외 |

- Figma의 ‘이전 7일’ 표기를 유지하고, 최근 7일 중 오늘은 별도 그룹에 표시한다. 12월 19일 00시 정각은 최근 범위에 포함하며 그 직전은 오래된 알림이다.
- 최근 7일에 미읽음이 하나라도 있으면 배지를 표시하고 모두 읽음을 활성화한다. 일괄 요청은 스크롤 위치와 관계없이 이 범위의 미읽음만 처리한다. 기존 읽은 시각은 보존한다.
- 오래된 미읽음만 남으면 홈 배지를 숨기고 모두 읽음을 비활성화한다. 해당 행은 미읽음 표시를 유지하며 직접 선택해 읽고 이동할 수 있다. 자정에 그룹이 바뀌어도 읽음으로 바꾸거나 기록을 삭제하지 않는다.

## 이동과 예외

- 종의 배지는 `NotificationBadge`, 탭은 `showNotificationSheet`로 연결한다. 이동할 항목은 읽음 성공 후 시트를 닫고 아래 콜백을 한 번 호출한다. 이미 읽은 항목은 재요청 없이 이동한다. 필요한 콜백이 없으면 안내하고, 읽음 실패 시 기존 상태를 유지해 다시 누를 수 있다. 서비스 공지는 읽음만 처리하며 시트를 유지한다.

| FE 합성 유형 | 아이콘 | 선택 시 동작 |
| --- | --- | --- |
| monthlyReport | Report | `onOpenReport(DateTime(year, month))`로 받은 연월을 `YearMonth`로 변환해 홈의 `onReport`로 `/reports/:yearMonth` 이동 |
| adReward | Refill | `onShowUsage`로 홈 남은 AI 답글 카드 표시 |
| monthlyRefill | Refill | `onShowUsage`로 홈 남은 AI 답글 카드 표시 |
| noticeExpired | Megaphone | `onNoticeEdit`로 가게 공지 편집 연결 |
| creditLow | Refill (임시) | `onShowUsage`로 홈 남은 AI 답글 카드 표시 |
| creditExhausted | Refill (임시) | `onShowUsage`로 홈 남은 AI 답글 카드 표시 |
| serviceNotice | Megaphone (임시) | 읽음만 처리. 화면 이동과 대상 부재 안내 없음 |

리포트 알림을 읽어도 도착 팝업의 월별 노출 기록을 변경하지 않는다. 팝업이 표시돼도 알림은 읽음으로 바뀌지 않는다. 시트가 열려 있으면 기존 `ReportArrivalListener`가 팝업을 보류한다.

### 임시 디자인과 이동 정책

부족·소진·서비스 공지는 전용 디자인 확정 전까지 기존 아이콘과 읽음 상태별 행을 재사용한다. 서비스 공지의 이동 대상은 미정이다. 가게 공지 기간 종료와 같은 아이콘을 사용해도 가게 공지 편집을 호출하지 않는다. 신규 문구는 표시 검증용 합성 예시다.

### 알림 발생 정책과 구현 범위

- 크레딧 알림은 광고 보상 5회 지급, 매월 1일 30회 충전, 잔여 3회 이하, 소진 시 발생한다. 잔여 3회 이하 알림은 월 1회로 제한한다. 소진 알림이 이 제한을 공유하는지는 별도 확인이 필요하다.
- 기획상 같은 종류의 알림은 최신 내용으로 교체하고, 서비스 공지에는 업데이트·점검·이벤트가 포함된다. 같은 종류를 구분하는 키와 서비스 공지 이동 대상은 협의한다.
- 위 표는 화면 검증용 합성 알림 7종이다. 부족·소진 및 서비스 공지 발행, 동일 종류 교체와 월별 발송 제한은 이번 화면 구현 범위에 포함하지 않는다. 최종 서버 유형 코드와 미연결 안내 문구도 협의 대상이다.

## 요청과 응답

[Reply_BE 공통 구현](https://github.com/UMC11th-Reply/Reply_BE/tree/03cea77f5cc8b8cc294df52f791fa183d1e97b8f/src/main/java/com/umc/reply/global)의 `ApiResponse<T>`와 공통 예외 처리를 따른다. 아래는 상대 경로와 데이터 계약 제안이다. Swagger의 v1 표기와 별개로 `/api/v1` 접두사 적용 여부는 BE와 확인한다. 회원과 가게 접근 권한은 서버에서 검증한다.

| 요청 예시 | 요청 본문 | 성공 시 data |
| --- | --- | --- |
| `GET /notifications` | 없음 | KST 기준 최근 1개월의 발생 시각 내림차순 배열, 없으면 빈 배열 |
| `PATCH /notifications/report/read` | 없음 | 오래된 알림 포함, 선택한 한 건의 읽은 시각 |
| `PATCH /notifications/read-all` | `{"notificationIds":["report","reward"]}` | 최근 7일 내 미읽음의 일괄 읽은 시각 |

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

일괄 요청 예시의 ID는 오늘과 이전 7일 그룹의 미읽음만 포함한다. 서버에서도 회원·가게와 요청별 기간을 확인하도록 제안한다. 단건 읽음에는 최근 7일 제한을 적용하지 않는다. 읽음 처리는 멱등으로 제안한다. 기존 읽은 시각은 보존하고 일괄 요청은 대상 ID를 검증한 후 한 트랜잭션으로 처리한다. 페이징 도입 시 전체 범위와 새 알림 유입 시점, 서버 집계 방식은 다시 합의한다.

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

KST 자정을 UTC 시각으로 변환한 뒤 다음 조회 조건을 제안한다. 12월 25일 기준으로 목록 시작은 11월 24일 15시 UTC, 최근 7일 시작은 12월 18일 15시 UTC다.

- 목록은 `occurred_at >= :month_start AND occurred_at <= :now`를 사용한다.
- 배지와 일괄 읽음은 `occurred_at >= :recent_start AND occurred_at <= :now AND read_at IS NULL`을 사용한다.
- 표시 기간과 저장소의 보존 정책은 별개다. 서버의 실제 보존 기간과 삭제 시점은 협의한다.

조회 인덱스 후보는 `(member_id, store_id, occurred_at DESC, id DESC)`, 중복 방지 제약 후보는 `UNIQUE (member_id, store_id, dedup_key)`다. 실제 도메인 키, 가게가 없는 회원 처리와 대상 유효성 검증은 협의한다.
