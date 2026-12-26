# E101 · G106 월별 리포트 API 및 ERD 협의안

[FE #18](https://github.com/UMC11th-Reply/Reply_FE/issues/18)은 합성 데이터로 동작한다. 실제 집계 서버, AI 요약 생성, 푸시 발송은 포함하지 않는다. 아래 경로, 필드, 테이블은 모두 제안이며 서버 담당과 합의한 뒤 확정한다.

## 화면 기준

- 홈(E101)과 마이(G106)는 `MonthlyReportScreen`을 함께 쓴다. '고쳐볼 점'은 홈 시안에만 있어 `showImprovement`로 구분한다.
- 진행 중인 달을 뺀 최근 3개월을 조회한다. 월 경계는 한국 시간 매월 1일 0시로 가정한다.
- 도착 배너는 발행 후 7일 동안 표시한다. 앱을 켜 둔 채 7일이 지나거나 달이 바뀌면 그 시각과 앱 복귀 시점에 배너, 팝업, 월 목록을 다시 확인한다. 팝업은 월마다 한 번 표시하고, 표시 여부를 사용자·가게·연월별로 기기에 저장한다. 로그인과 가게 선택이 연결되기 전에는 임시 ID를 쓴다.
- 기록 1개를 리뷰 1건으로 센다. '확인 필요'는 시안 수치에 맞춰 칭찬이 아닌 리뷰 전체로 가정한다.
- 오류, 빈 화면, 0건 문구는 전용 시안이 없어 임시로 작성했다.

## 요청

| 기능 | 요청 | 성공 시 data |
| --- | --- | --- |
| 조회 가능 월 | `GET /api/v1/reports` | 최신순 최대 3개월, 없으면 빈 배열 |
| 월별 상세 | `GET /api/v1/reports/{yearMonth}` | 해당 월의 리포트 |

인증된 소유자의 가게로 범위를 한정한다. 공통 응답은 `success`, `code`, `message`, `data`다.

### 조회 가능 월

```json
{
  "success": true,
  "code": "SUCCESS",
  "message": "요청에 성공했습니다.",
  "data": {
    "months": [
      { "yearMonth": "2026-11", "publishedAt": "2026-11-30T15:00:00Z" },
      { "yearMonth": "2026-10", "publishedAt": "2026-10-31T15:00:00Z" }
    ]
  }
}
```

### 월별 상세

```json
{
  "success": true,
  "code": "SUCCESS",
  "message": "요청에 성공했습니다.",
  "data": {
    "yearMonth": "2026-11",
    "summary": "라떼 칭찬이 꾸준히 많았어요.\n포장 이야기는 지난달보다 늘었어요.",
    "counts": { "total": 38, "praise": 24, "needsCheck": 14 },
    "previousCounts": { "total": 32, "praise": 20, "needsCheck": 12 },
    "situations": [
      { "type": "praise", "count": 24 },
      { "type": "complaint", "count": 8 },
      { "type": "request", "count": 4 },
      { "type": "severe", "count": 2 },
      { "type": "malicious", "count": 0 }
    ],
    "topIssues": [
      { "label": "포장", "count": 5, "previousCount": 3 }
    ],
    "improvement": {
      "headline": "포장 이야기가 지난달보다 2건 늘었어요.",
      "evidence": "'음료가 새서 왔어요' 같은 리뷰가 많았어요.",
      "suggestedNotice": "음료는 한 번 더 밀봉해서 보내 드려요."
    },
    "menuReactions": [{ "menu": "라떼", "good": 9, "bad": 1 }],
    "praiseQuotes": [
      {
        "replyId": "report-2026-11-praise-0",
        "review": "라떼가 진하고 쿠키도 너무 맛있었어요!",
        "rating": 5,
        "createdAt": "2026-11-26T03:00:00Z"
      }
    ],
    "requests": [{ "label": "아이스 음료 얼음 적게", "count": 3 }]
  }
}
```

- 지난달 자료가 없으면 `previousCounts`와 `previousCount`는 `null`이다. 자료는 있지만 실적이 없으면 `0`이다.
- 기록이 삭제되어 AI 문구를 다시 만들어야 하면 `summary`와 `improvement`는 `null`이다.
- `suggestedNotice`는 가게 공지 제한인 40자를 넘지 않는다. `rating`은 별점이 없으면 `null`이다.

### 실패 예시

발행되지 않았거나 조회 범위를 벗어난 월은 HTTP 404, 잘못된 연월 형식은 HTTP 400으로 제안한다.

```json
{"success":false,"code":"COMMON_NOT_FOUND","message":"요청한 대상을 찾을 수 없습니다.","data":null}
```

```json
{"success":false,"code":"COMMON_INVALID_INPUT","message":"입력값이 올바르지 않습니다.","data":null}
```

## PostgreSQL ERD 초안

`가게 (1) ── (N) monthly_report`, `가게 (1) ── (N) reply (1) ── (N) reply_insight`

### monthly_report

| 열 | 역할 및 자료형 제안 |
| --- | --- |
| id | PK |
| store_id | 가게 FK |
| year_month | date, 기준 월의 1일. `(store_id, year_month)`는 유일 |
| summary | text, AI 요약, NULL 가능 |
| improvement | jsonb, 고쳐볼 점과 공지 제안, NULL 가능 |
| published_at | timestamptz, 발행 시각 |
| needs_refresh | boolean, 기록 삭제 후 AI 문구 재생성 필요 여부 |

### reply_insight

| 열 | 역할 및 자료형 제안 |
| --- | --- |
| id | PK |
| reply_id | 답글 기록 FK, 기록 삭제 시 함께 삭제 |
| type | varchar, issue / menu / request |
| label | varchar, 포장·라떼 등 표시값 |
| sentiment | varchar, 메뉴 반응의 good / bad, 그 외 NULL |

## 삭제 반영

- 건수는 저장하지 않고 남아 있는 `reply`와 `reply_insight`에서 조회할 때 계산한다. 삭제한 달의 건수와 다음 달의 비교가 함께 바뀐다.
- 삭제한 기록의 달과 다음 달에 `needs_refresh`를 켠다. 문구를 다시 만들기 전에는 `null`로 응답한다.
- 앱은 답글 삭제에 성공하면 `replyRevisionProvider`를 바꾸고, 리포트는 이를 구독해 다시 조회한다.
- 목 저장소는 히스토리와 같은 `ReplyRepository`의 전체 기록을 센다. 기록을 모두 삭제해도 발행된 달은 0건으로 남는다.
