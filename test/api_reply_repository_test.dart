import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reply/data/repositories/api_reply_repository.dart';
import 'package:reply/data/repositories/reply_repository.dart';
import 'package:reply/domain/models/reply_record.dart';

import 'fake_api.dart';

const _complaint = {
  'id': 12,
  'review': '포장이 아쉬웠어요.',
  'content': '다음에는 더 꼼꼼히 포장할게요.',
  'rating': 3,
  'situation': 'SEVERE',
  'causes': ['PACKAGING', 'MISSING'],
  'urgent': true,
  'createdAt': '2026-12-20T09:30:00+09:00',
};

void main() {
  late FakeApi server;
  late ApiReplyRepository repo;

  setUp(() {
    server = FakeApi();
    repo = ApiReplyRepository(server.dio);
  });

  test('고른 조건을 서버 코드로 바꿔 보낸다', () async {
    server.succeed({
      'totalCount': 0,
      'items': <Object>[],
      'nextCursor': null,
      'causeCounts': <Object>[],
    });
    await repo.fetchReplies();
    expect(server.request.uri.path, '/api/v1/replies');
    expect(server.request.uri.queryParametersAll, {
      'size': ['20'],
    });

    await repo.fetchReplies(
      query: ReplyQuery(
        keyword: '케이크 & 쿠키',
        filters: const {ReplyFilter.urgent, ReplyFilter.complaint},
        cause: ReviewCause.missing,
        period: (start: DateTime(2026, 11, 9), end: DateTime(2026, 11, 20)),
      ),
      size: 3,
      cursor: 'next+/=',
    );
    expect(server.request.uri.queryParametersAll, {
      'keyword': ['케이크 & 쿠키'],
      'filters': ['URGENT', 'COMPLAINT', 'SEVERE', 'MALICIOUS'],
      'cause': ['MISSING'],
      'startDate': ['2026-11-09'],
      'endDate': ['2026-11-20'],
      'size': ['3'],
      'cursor': ['next+/='],
    });
  });

  test('목록 응답을 읽고, 리뷰가 없거나 모르는 코드가 와도 나머지를 보여 준다', () async {
    server.succeed({
      'totalCount': 31,
      'items': [
        _complaint,
        {
          'id': 11,
          'review': null,
          'content': '감사합니다.',
          'rating': null,
          'situation': null,
          'causes': <Object>[],
          'urgent': false,
          'createdAt': '2026-12-19T23:59:59+09:00',
        },
        {
          ..._complaint,
          'id': 10,
          'situation': 'NEW_SITUATION',
          'causes': ['NEW_CAUSE', 'TASTE'],
        },
      ],
      'nextCursor': 'abc',
      'causeCounts': [
        {'cause': 'TASTE', 'count': 4},
        {'cause': 'NEW_CAUSE', 'count': 3},
        {'cause': 'HYGIENE', 'count': 1},
      ],
    });
    final page = await repo.fetchReplies();
    expect((page.totalCount, page.nextCursor), (31, 'abc'));
    expect(page.causeCounts.entries.map((e) => (e.key, e.value)), [
      (ReviewCause.taste, 4),
      (ReviewCause.hygiene, 1),
    ]);
    final [complaint, polished, unknown] = page.items;
    expect(complaint.id, '12');
    expect(complaint.review, '포장이 아쉬웠어요.');
    expect(complaint.reply, '다음에는 더 꼼꼼히 포장할게요.');
    expect(complaint.rating, 3);
    expect(complaint.situation, ReviewSituation.severe);
    expect(complaint.causes, [ReviewCause.packaging, ReviewCause.missing]);
    expect(complaint.urgent, isTrue);
    expect(complaint.createdAt, DateTime.utc(2026, 12, 20, 0, 30));
    expect(
      (polished.review, polished.situation, polished.rating),
      (null, null, null),
    );
    expect(unknown.situation, isNull);
    expect(unknown.causes, [ReviewCause.taste]);
  });

  test('앱의 상황, 원인 이름은 서버 코드와 같다', () {
    List<String> codes(List<Enum> values) => [
      for (final value in values) value.name.toUpperCase(),
    ];
    expect(codes(ReviewSituation.values), [
      'PRAISE',
      'COMPLAINT',
      'SEVERE',
      'REQUEST',
      'MALICIOUS',
    ]);
    expect(codes(ReviewCause.values), [
      'TASTE',
      'QUANTITY',
      'PACKAGING',
      'DELIVERY',
      'DELAY',
      'MISSING',
      'HYGIENE',
      'PRICE',
      'SERVICE',
    ]);
  });

  test('상세를 읽고 지운다', () async {
    server.succeed(_complaint);
    expect((await repo.fetchReply('12')).id, '12');
    expect(server.request.uri.path, '/api/v1/replies/12');

    server.succeed(null);
    await repo.deleteReply('12');
    expect(server.request.method, 'DELETE');
    expect(server.request.uri.path, '/api/v1/replies/12');
  });

  test('없는 답글과 잘못된 주소의 404를 구분한다', () async {
    server.fail(404, 'REPLY_NOT_FOUND');
    for (final request in [repo.fetchReply, repo.deleteReply]) {
      await expectLater(request('12'), throwsA(isA<ReplyNotFound>()));
    }
    server.fail(404, 'COMMON_NOT_FOUND');
    for (final request in [repo.fetchReply, repo.deleteReply]) {
      await expectLater(request('12'), throwsA(isA<DioException>()));
    }
  });

  test('전체 삭제는 날짜 없이, 기간 삭제는 시작과 끝을 함께 보낸다', () async {
    server.succeed({'deletedCount': 4});
    await repo.deleteAllReplies();
    expect(server.request.method, 'DELETE');
    expect(server.request.uri.path, '/api/v1/replies');
    expect(server.request.uri.queryParameters, isEmpty);

    await repo.deleteAllReplies(
      period: (start: DateTime(2026, 11, 10), end: DateTime(2026, 11, 10)),
    );
    expect(server.request.uri.queryParameters, {
      'startDate': '2026-11-10',
      'endDate': '2026-11-10',
    });
  });
}
