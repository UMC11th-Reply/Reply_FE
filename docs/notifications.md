# D108 인앱 알림

`ApiNotificationRepository`가 서버의 알림 API를 부른다. 요청과 응답 형식은 서버의 Swagger(`/swagger-ui.html`)를 따르고, 여기에는 앱이 지키는 규칙만 적는다. 푸시와 G103 알림 설정은 포함하지 않는다.

| 화면 | 요청 |
| --- | --- |
| 홈 배지, 알림 시트 | `GET /api/v1/notifications` |
| 알림을 눌러 읽기 | `PATCH /api/v1/notifications/{id}/read` |
| 모두 읽음 | `PATCH /api/v1/notifications/read-all` |
| 밀어서 삭제 | `DELETE /api/v1/notifications/{id}` |

## 목록

- 서버가 최근 한 달의 알림을 최신순으로 준다. 앱은 한국 시간 0시를 기준으로 '오늘'과 '이전 알림'으로만 나누고, 알림이 없는 쪽은 제목도 숨긴다.
- 홈 배지와 모두 읽음은 한 달 전체를 따른다. 안 읽은 알림이 없으면 배지를 숨기고 모두 읽음을 막는다.
- 홈에 들어올 때, 앱으로 돌아올 때, 시트를 열 때 다시 받는다. 다시 받지 못하면 받아 둔 목록을 그대로 보여 준다.

## 읽음과 삭제

- 읽음에 성공하면 시트를 닫고 아래 화면으로 이동한다. 이미 읽은 알림은 요청 없이 이동한다.
- 밀어서 나온 [삭제]를 누르면 확인 없이 지운다(1665:18111). 음성 안내에서는 밀지 않고 지울 수 있다.
- 요청이 끝난 뒤에 목록을 바꾸고, 실패하면 그대로 두고 알린다. 한 번에 한 요청만 보낸다.
- 서버는 모두 읽음 요청을 받은 때까지 온 알림을 읽음으로 바꾼다. 보내는 동안 목록을 새로 받았으면 끝난 뒤 한 번 더 받아 서버와 맞춘다.
- `NOTIFICATION_NOT_FOUND`는 다른 기기에서 이미 지운 알림이라 성공으로 본다.

## 이동

| 종류 | 누르면 |
| --- | --- |
| `MONTHLY_REPORT` | `target.yearMonth`의 리포트 |
| `AD_REWARD`, `MONTHLY_REFILL`, `CREDIT_LOW`, `CREDIT_EXHAUSTED` | 홈의 남은 AI 답글 |
| `NOTICE_EXPIRED` | 가게 공지 편집 |
| `FEEDBACK_ANSWER` | `target.feedbackId`의 문의 상세 |
| `SERVICE_NOTICE`, 앱이 모르는 종류 | 읽음만 처리하고 시트에 남는다 |

부족, 소진, 서비스 공지, 문의 답변은 전용 아이콘이 시안에 없어 비슷한 알림의 아이콘을 쓴다.
