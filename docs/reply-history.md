# F101-0 · F101 · F102 답글 기록 API 및 ERD 협의안

[FE #17](https://github.com/UMC11th-Reply/Reply_FE/issues/17)에서는 합성 데이터로 동작한다. 목 저장소의 변경은 앱 재시작 시 초기화된다. 실제 서버 호출이나 DB 변경은 없다.

## 서버 공통 규칙

[Reply_BE dev 검토 기준](https://github.com/UMC11th-Reply/Reply_BE/tree/ab6cb0ac0bf94a1e8f4fefce17e541c1f4554312/src/main/java/com/umc/reply/global)의 `ApiResponse<T>`, `CommonErrorCode`, `GlobalExceptionHandler`, `SwaggerConfig`를 따른다. 공통 응답은 `success`, `code`, `message`, `data` 네 필드다. Swagger UI는 `/swagger-ui.html`이고 문서에는 v1과 HTTP Bearer 방식이 정의되어 있다. 답글 컨트롤러와 공통 경로 접두사는 확인되지 않아 아래 경로와 데이터 계약은 제안이다.

## 요청 예시

| 기능 | 요청 | 성공 시 data |
| --- | --- | --- |
| F101-0 최근 답글 | `GET /api/v1/replies?limit=3` | 최신순 기록 배열, 없으면 빈 배열 |
| F101 히스토리 | `GET /api/v1/replies` | 최신순 기록 배열 |
| F101 검색·필터 | `GET /api/v1/replies?keyword=라떼&filters=praise&filters=taste` | 조건에 맞는 기록 배열 |
| F102 상세 | `GET /api/v1/replies/sample-1` | 단일 기록 |
| F102 개별 삭제 | `DELETE /api/v1/replies/sample-1` | `null` |
| F101 전체 삭제 | `DELETE /api/v1/replies` | `null` |

- 모든 예시는 인증된 소유자의 가게 범위로 한정한다. 가게 식별과 권한 검증 방식은 협의한다. 사용자 입력은 URL 인코딩하고 검색어나 본문을 로그에 남기지 않는다.
- 검색 대상은 리뷰와 답글이다. 목 구현에서만 검색어와 필터는 AND, 선택한 필터끼리는 OR를 적용한다. 맛·위생은 분류, 긴급은 별도 플래그다. 추가 분류, 결합 방식, 페이지 처리 및 전체 건수 전달 방식은 미정이다.
- 검색 입력·포커스·검색 결과·필터 적용 중에는 전체 삭제를 막는다. 삭제 범위를 서버와 합의하기 전에는 전체 삭제 API를 연결하지 않는다. 전체 삭제 시 확인 건수와 실제 대상이 달라지는 경우의 처리도 협의한다.
- 실제 연동 시 `ReplyRepository` 구현에서 Dio 서비스의 응답을 변환한다. 화면은 성공한 기록과 오류 상태만 받는다. 복사는 사용자가 요청했을 때 기기에서 처리한다.

### 상세 성공 예시

```json
{
  "success": true,
  "code": "SUCCESS",
  "message": "요청에 성공했습니다.",
  "data": {
    "id": "sample-1",
    "review": "라떼가 고소하고 쿠키도 바삭했어요!",
    "reply": "고소한 라떼와 쿠키를 함께 즐겨 주셔서 감사해요. 다음에도 맛있게 준비할게요.",
    "situation": "praise",
    "category": "맛",
    "urgent": false,
    "rating": 5,
    "createdAt": "2026-12-24T07:00:00Z"
  }
}
```

목록은 위 기록을 배열로 감싼다. 삭제 성공은 `ApiResponse.ok()`를 가정한다.

```json
{"success":true,"code":"SUCCESS","message":"요청에 성공했습니다.","data":null}
```

### 실패 예시

기록이 없으면 HTTP 404, 잘못된 입력은 HTTP 400으로 제안한다. 필드 검증 실패 시 공통 처리기가 `data`에 필드별 오류 맵을 넣을 수 있다.

```json
{"success":false,"code":"COMMON_NOT_FOUND","message":"요청한 대상을 찾을 수 없습니다.","data":null}
```

```json
{"success":false,"code":"COMMON_INVALID_INPUT","message":"입력값이 올바르지 않습니다.","data":null}
```

## PostgreSQL ERD 초안

`회원 (1) ── (N) 가게 (1) ── (N) reply`로 제안한다. 키보드가 저장한 기록과 앱이 조회하는 기록은 같은 테이블을 사용하고, 필드와 저장 시점은 키보드 담당자와 조율한다. 실제 소유 관계, 테이블명, 키 자료형은 BE 도메인과 합의한다.

| 열 | 역할 및 자료형 제안 |
| --- | --- |
| id | PK, 앱에는 문자열로 전달 |
| store_id | 가게 FK, 참조 키와 동일한 자료형 |
| review, reply | text, 리뷰와 생성한 답글 |
| situation | varchar, praise / complaint / severe / request |
| category | varchar, 분류 표시값 |
| urgent | boolean, 긴급 여부 |
| rating | smallint, 별점이 없으면 NULL |
| created_at | timestamptz, 앱에서는 ISO 8601을 로컬 날짜로 그룹화 |

- 최신순 조회 인덱스 후보는 `(store_id, created_at DESC, id DESC)`다. 날짜 경계와 리포트 기준 시간대는 협의한다.
- 답글 기록 삭제와 회원 탈퇴에는 물리 삭제를 적용한다. 탈퇴 시 연관 레코드 정리 순서와 트랜잭션 경계는 서버에서 정한다.
- 리포트는 남아 있는 기록으로 집계한다. 집계 캐시를 둔다면 삭제한 기록의 해당 월을 무효화하고 재계산해야 한다. 리포트 구현은 #18 범위다.
