import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reply/data/repositories/mock_reply_repository.dart';
import 'package:reply/data/repositories/reply_repository.dart';
import 'package:reply/domain/models/reply_record.dart';
import 'package:reply/ui/history/reply_history_view_model.dart';

class _SlowRepository extends MockReplyRepository {
  final gate = Completer<void>();
  int calls = 0;

  @override
  Future<void> deleteReply(String id) async {
    calls++;
    await gate.future;
    await super.deleteReply(id);
  }
}

/// 목록을 [gate]가 열릴 때 준다. 내용은 요청을 받은 때의 것이다.
class _LateRepository extends MockReplyRepository {
  Completer<void>? gate;

  @override
  Future<ReplyPage> fetchReplies({
    ReplyQuery query = const ReplyQuery(),
    int size = 20,
    String? cursor,
  }) async {
    final gate = this.gate;
    final page = await super.fetchReplies(
      query: query,
      size: size,
      cursor: cursor,
    );
    await gate?.future;
    return page;
  }
}

/// 답글 45개를 20개씩 나눠 준다. 이어서 받는 요청은 [gate]가 열릴 때까지 기다린다.
class _PagedRepository extends MockReplyRepository {
  _PagedRepository()
    : super(
        records: [
          for (var i = 0; i < 45; i++)
            _sample(
              '$i',
              DateTime(2026, 12, 20, 12).subtract(Duration(hours: i)),
            ),
        ],
      );

  final cursors = <String?>[];
  Completer<void>? gate;

  @override
  Future<ReplyPage> fetchReplies({
    ReplyQuery query = const ReplyQuery(),
    int size = 20,
    String? cursor,
  }) async {
    cursors.add(cursor);
    if (cursor != null) await gate?.future;
    return super.fetchReplies(query: query, size: size, cursor: cursor);
  }
}

ReplyRecord _sample(
  String id,
  DateTime createdAt, {
  ReviewSituation situation = ReviewSituation.request,
  List<ReviewCause> causes = const [],
}) => ReplyRecord(
  id: id,
  review: '예시',
  reply: '답변',
  createdAt: createdAt,
  situation: situation,
  causes: causes,
);

/// 히스토리를 열어 둔 상태와 같이 구독한다.
ProviderContainer _open(MockReplyRepository repo) {
  final container = ProviderContainer.test(
    overrides: [replyRepositoryProvider.overrideWithValue(repo)],
  );
  container.listen(replyHistoryProvider, (_, _) {});
  return container;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('최신 3건, 원문과 답글 검색, 긴급과 불만, 원인 필터', () async {
    final repo = MockReplyRepository();
    Future<List<String>> ids(ReplyQuery query) async => [
      for (final record in (await repo.fetchReplies(query: query)).items)
        record.id,
    ];
    final recent = await repo.fetchReplies(size: 3);
    expect(recent.items.map((r) => r.id), ['sample-1', 'sample-2', 'sample-3']);
    expect(recent.totalCount, 4);
    for (final word in ['케이크', '받침']) {
      expect(await ids(ReplyQuery(keyword: word)), ['sample-2']);
    }
    for (final (filters, expected) in [
      ({ReplyFilter.urgent}, ['sample-4']),
      // 불만은 심각한 불만까지 함께 찾는다.
      ({ReplyFilter.complaint}, ['sample-2', 'sample-4']),
      // 여러 개를 고르면 하나라도 맞는 답글을 모두 찾는다.
      ({ReplyFilter.praise, ReplyFilter.request}, ['sample-1', 'sample-3']),
    ]) {
      expect(await ids(ReplyQuery(filters: filters)), expected);
    }
    expect(
      await ids(
        const ReplyQuery(
          filters: {ReplyFilter.complaint},
          cause: ReviewCause.hygiene,
        ),
      ),
      ['sample-4'],
    );
  });

  test('물리 삭제 시 상세에서 사라지고 최근 답글과 전체 목록에 반영한다', () async {
    final repo = _SlowRepository();
    final container = _open(repo);
    container.listen(recentRepliesProvider, (_, _) {});
    Future<int> total() async =>
        (await container.read(replyHistoryProvider.future)).totalCount;
    expect(await total(), 4);
    expect(
      (await container.read(recentRepliesProvider.future)).first.id,
      'sample-1',
    );
    final deletion = container.read(replyDeletionProvider.notifier);
    final first = deletion.deleteOne('sample-1');
    expect(await deletion.deleteOne('sample-1'), isFalse);
    expect(await deletion.deleteAll(), isFalse);
    expect(repo.calls, 1);
    repo.gate.complete();
    expect(await first, isTrue);
    await expectLater(
      repo.fetchReply('sample-1'),
      throwsA(isA<ReplyNotFound>()),
    );
    expect(
      (await container.read(recentRepliesProvider.future)).last.id,
      'sample-4',
    );
    expect(await total(), 3);
    expect(await deletion.deleteAll(), isTrue);
    expect(await container.read(recentRepliesProvider.future), isEmpty);
    expect((await container.read(replyHistoryProvider.future)).items, isEmpty);
  });

  test('이미 지워진 답글을 지우면 성공으로 보고 목록에서 뺀다', () async {
    final repo = MockReplyRepository();
    final c = _open(repo);
    await c.read(replyHistoryProvider.future);
    // 다른 기기에서 먼저 지운 상황이다.
    await repo.deleteReply('sample-2');
    expect(
      await c.read(replyDeletionProvider.notifier).deleteOne('sample-2'),
      isTrue,
    );
    final page = await c.read(replyHistoryProvider.future);
    expect(page.items.map((r) => r.id), ['sample-1', 'sample-3', 'sample-4']);
    expect(page.totalCount, 3);
  });

  for (final searching in [false, true]) {
    final when = searching ? '새 조건으로' : '처음';
    test('목록을 $when 받는 동안 지운 답글은 받은 목록에도 없다', () async {
      final repo = _LateRepository();
      final gate = Completer<void>();
      if (!searching) repo.gate = gate;
      final c = _open(repo);
      if (searching) {
        await c.read(replyHistoryProvider.future);
        repo.gate = gate;
        c.read(replyQueryProvider.notifier).toggle(ReplyFilter.complaint);
      }
      expect(
        await c.read(replyDeletionProvider.notifier).deleteOne('sample-2'),
        isTrue,
      );
      // 앞 조건의 목록을 새 조건의 결과로 보여 주지 않는다.
      expect(c.read(replyHistoryProvider).isLoading, isTrue);
      gate.complete();
      final page = await c.read(replyHistoryProvider.future);
      expect(
        page.items.map((r) => r.id),
        searching ? ['sample-4'] : ['sample-1', 'sample-3', 'sample-4'],
      );
      expect(page.totalCount, page.items.length);
    });
  }

  test('검색과 필터를 고른 채로도 모두 지우고, 기간을 고르면 그 기간만 지운다', () async {
    final repo = MockReplyRepository(
      records: [
        for (final day in [9, 10, 20, 21])
          _sample('$day', DateTime(2026, 11, day, 23, 59)),
      ],
    );
    final c = _open(repo);
    final query = c.read(replyQueryProvider.notifier)
      ..search('  없는 말  ')
      ..toggle(ReplyFilter.praise);
    expect(c.read(replyQueryProvider).keyword, '없는 말');
    expect((await c.read(replyHistoryProvider.future)).totalCount, 0);

    final period = (start: DateTime(2026, 11, 10), end: DateTime(2026, 11, 20));
    final deletion = c.read(replyDeletionProvider.notifier);
    expect(await deletion.deleteAll(period: period), isTrue);
    expect(repo.records.map((r) => r.id), ['21', '9']);

    query
      ..search('')
      ..toggle(null);
    expect((await c.read(replyHistoryProvider.future)).totalCount, 2);
    expect(await deletion.deleteAll(), isTrue);
    expect(repo.records, isEmpty);
  });

  test('원인은 하나만 고르고, 불만을 풀면 함께 풀린다', () {
    final c = _open(MockReplyRepository());
    final query = c.read(replyQueryProvider.notifier);
    ReviewCause? cause() => c.read(replyQueryProvider).cause;

    query
      ..toggle(ReplyFilter.complaint)
      ..toggleCause(ReviewCause.taste)
      ..toggleCause(ReviewCause.hygiene);
    expect(cause(), ReviewCause.hygiene);
    query.toggleCause(ReviewCause.hygiene);
    expect(cause(), isNull);

    query
      ..toggleCause(ReviewCause.taste)
      ..toggle(ReplyFilter.urgent);
    expect(cause(), ReviewCause.taste);
    query.toggle(ReplyFilter.complaint);
    expect(cause(), isNull);
    expect(c.read(replyQueryProvider).filters, {ReplyFilter.urgent});

    query
      ..toggle(ReplyFilter.complaint)
      ..toggleCause(ReviewCause.taste)
      ..toggle(null);
    expect(c.read(replyQueryProvider).isUnrestricted, isTrue);
  });

  group('나눠 받기', () {
    test('이어서 받은 답글을 뒤에 붙이고, 같은 요청을 두 번 보내지 않는다', () async {
      final repo = _PagedRepository();
      final c = _open(repo);
      final first = await c.read(replyHistoryProvider.future);
      expect((first.items.length, first.totalCount), (20, 45));

      final history = c.read(replyHistoryProvider.notifier);
      await Future.wait([history.loadMore(), history.loadMore()]);
      await history.loadMore();
      // 마지막까지 받은 뒤에는 더 부르지 않는다.
      await history.loadMore();
      final page = c.read(replyHistoryProvider).requireValue;
      expect(page.items.map((r) => r.id), [for (var i = 0; i < 45; i++) '$i']);
      expect(page.nextCursor, isNull);
      expect(repo.cursors, [isNull, isNotNull, isNotNull]);
    });

    test('실패하면 받은 답글을 유지하고 다시 받을 수 있다', () async {
      final repo = _PagedRepository()..gate = Completer();
      final c = _open(repo);
      await c.read(replyHistoryProvider.future);
      final history = c.read(replyHistoryProvider.notifier);
      final failed = expectLater(history.loadMore(), throwsStateError);
      repo.gate!.completeError(StateError('조회 실패'));
      await failed;
      expect(c.read(replyHistoryProvider).requireValue.items, hasLength(20));
      repo.gate = null;
      await history.loadMore();
      expect(c.read(replyHistoryProvider).requireValue.items, hasLength(40));
    });

    test('받는 동안 조건을 바꾸면 늦게 온 결과를 버리고 새 조건으로 이어 받는다', () async {
      final gate = Completer<void>();
      final repo = _PagedRepository()..gate = gate;
      final c = _open(repo);
      await c.read(replyHistoryProvider.future);
      final history = c.read(replyHistoryProvider.notifier);
      int loaded() => c.read(replyHistoryProvider).requireValue.items.length;
      final late = history.loadMore();
      c.read(replyQueryProvider.notifier).toggle(ReplyFilter.request);
      await c.read(replyHistoryProvider.future);

      // 앞 조건의 결과가 아직 오지 않았어도 새 조건의 다음 답글을 받는다.
      repo.gate = null;
      await history.loadMore();
      expect(loaded(), 40);
      gate.complete();
      await late;
      expect(loaded(), 40);
      expect(repo.cursors, [isNull, isNotNull, isNull, isNotNull]);
    });

    test('받는 동안 하나를 지워도 지운 답글만 빠진다', () async {
      final repo = _PagedRepository()..gate = Completer();
      final c = _open(repo);
      await c.read(replyHistoryProvider.future);
      final more = c.read(replyHistoryProvider.notifier).loadMore();
      await c.read(replyDeletionProvider.notifier).deleteOne('3');
      repo.gate!.complete();
      await more;
      final page = c.read(replyHistoryProvider).requireValue;
      expect(page.totalCount, 44);
      expect(page.items.map((r) => r.id), [
        for (var i = 0; i < 40; i++)
          if (i != 3) '$i',
      ]);
      // 처음부터 다시 받지 않는다.
      expect(repo.cursors, [isNull, isNotNull]);
    });
  });

  test('아직 받지 않은 답글을 지우면 건수가 맞도록 목록을 다시 받는다', () async {
    final c = _open(_PagedRepository());
    await c.read(replyHistoryProvider.future);
    await c.read(replyDeletionProvider.notifier).deleteOne('30');
    expect((await c.read(replyHistoryProvider.future)).totalCount, 44);
  });

  test('불만 답글을 지우면 그 답글의 원인 건수도 줄어든다', () {
    final page = ReplyPage(
      items: [
        _sample(
          'complaint',
          DateTime(2026, 12, 2),
          situation: ReviewSituation.malicious,
          causes: const [ReviewCause.taste, ReviewCause.hygiene],
        ),
        _sample(
          'request',
          DateTime(2026, 12),
          causes: const [ReviewCause.taste],
        ),
      ],
      totalCount: 9,
      causeCounts: const {ReviewCause.taste: 4, ReviewCause.hygiene: 1},
    );
    final complaint = page.without('complaint');
    expect(complaint.totalCount, 8);
    expect(complaint.causeCounts, {ReviewCause.taste: 3});
    // 원인 건수는 불만 답글만 센다.
    expect(page.without('request').causeCounts, page.causeCounts);
    expect(page.without('missing'), same(page));
  });

  test('생성 시각을 로컬 날짜별로 묶고 받은 순서를 지킨다', () {
    final groups = groupByDay([
      for (final (day, hour) in [(24, 15), (24, 0), (23, 23)])
        _sample('$day-$hour', DateTime(2026, 12, day, hour)),
    ]);
    expect(groups.keys, [DateTime(2026, 12, 24), DateTime(2026, 12, 23)]);
    expect(groups.values.first.map((r) => r.id), ['24-15', '24-0']);
  });
}
