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

void main() {
  test('최신 3건, 원문과 답글 검색, 긴급과 카테고리 필터', () async {
    final repo = MockReplyRepository();
    final recent = await repo.fetchReplies(limit: 3);
    expect(recent.map((r) => r.id), ['sample-1', 'sample-2', 'sample-3']);
    for (final word in ['케이크', '받침']) {
      final matches = await repo.fetchReplies(query: ReplyQuery(keyword: word));
      expect(matches.single.id, 'sample-2');
    }
    for (final filter in [ReplyFilter.urgent, ReplyFilter.hygiene]) {
      final matches = await repo.fetchReplies(
        query: ReplyQuery(filters: {filter}),
      );
      expect(matches.single.id, 'sample-4');
    }
  });

  test('물리 삭제 시 상세에서 사라지고 최근 답글과 전체 목록을 다시 읽는다', () async {
    final repo = _SlowRepository();
    final container = ProviderContainer.test(
      overrides: [replyRepositoryProvider.overrideWithValue(repo)],
    );
    container.listen(recentRepliesProvider, (_, _) {});
    container.listen(replyHistoryProvider, (_, _) {});
    expect((await container.read(replyHistoryProvider.future)).count, 4);
    expect(
      (await container.read(recentRepliesProvider.future)).first.id,
      'sample-1',
    );
    final deletion = container.read(replyDeletionProvider.notifier);
    final first = deletion.deleteOne('sample-1');
    expect(await deletion.deleteOne('sample-1'), isFalse);
    expect(await deletion.deleteAll(draft: ''), isFalse);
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
    expect((await container.read(replyHistoryProvider.future)).count, 3);
    expect(await deletion.deleteAll(draft: ''), isTrue);
    expect(await container.read(recentRepliesProvider.future), isEmpty);
    expect((await container.read(replyHistoryProvider.future)).groups, isEmpty);
  });

  test('검색어 입력 중, 검색 결과, 다중 필터에서 전체 삭제를 거부한다', () async {
    final c = ProviderContainer.test(
      overrides: [
        replyRepositoryProvider.overrideWithValue(MockReplyRepository()),
      ],
    );
    c.listen(replyQueryProvider, (_, _) {});
    final deletion = c.read(replyDeletionProvider.notifier);
    final query = c.read(replyQueryProvider.notifier);
    expect(await deletion.deleteAll(draft: '작성 중'), isFalse);
    query.search('  라떼  ');
    expect(c.read(replyQueryProvider).keyword, '라떼');
    expect(await deletion.deleteAll(draft: ''), isFalse);
    query.search('');
    query.toggle(ReplyFilter.request);
    query.toggle(ReplyFilter.complaint);
    expect(c.read(replyQueryProvider).filters, hasLength(2));
    expect(await deletion.deleteAll(draft: ''), isFalse);
    expect(await c.read(replyRepositoryProvider).fetchReplies(), hasLength(4));
  });

  test('생성 시각을 로컬 날짜별로 묶고 같은 날짜에서 최신순으로 표시한다', () async {
    ReplyRecord sample(int day, int hour) => ReplyRecord(
      id: '$day-$hour',
      review: '예시',
      reply: '답변',
      createdAt: DateTime(2026, 12, day, hour),
      situation: ReplyFilter.request,
      category: '음료',
    );
    final repo = MockReplyRepository(
      records: [sample(23, 23), sample(24, 0), sample(24, 15)],
    );
    final c = ProviderContainer.test(
      overrides: [replyRepositoryProvider.overrideWithValue(repo)],
    );
    c.listen(replyHistoryProvider, (_, _) {});
    final history = await c.read(replyHistoryProvider.future);
    expect(history.groups.keys, [
      DateTime(2026, 12, 24),
      DateTime(2026, 12, 23),
    ]);
    expect(history.groups.values.first.map((r) => r.id), ['24-15', '24-0']);
  });
}
