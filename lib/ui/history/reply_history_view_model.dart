import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/mock_reply_repository.dart';
import '../../data/repositories/reply_repository.dart';
import '../../data/repositories/sample_replies_provider.dart';
import '../../domain/models/reply_record.dart';

final replyRepositoryProvider = Provider<ReplyRepository>(
  (ref) =>
      MockReplyRepository(records: ref.watch(sampleRepliesProvider).records),
);

final replyQueryProvider =
    NotifierProvider.autoDispose<ReplyHistoryViewModel, ReplyQuery>(
      ReplyHistoryViewModel.new,
    );

class ReplyHistoryViewModel extends Notifier<ReplyQuery> {
  @override
  ReplyQuery build() => const ReplyQuery();

  void search(String input) {
    final word = input.trim();
    if (word != state.keyword) {
      state = ReplyQuery(keyword: word, filters: state.filters);
    }
  }

  void toggle(ReplyFilter? filter) {
    final selected = {...state.filters};
    if (filter == null) {
      if (selected.isEmpty) return;
      selected.clear();
    } else if (!selected.add(filter)) {
      selected.remove(filter);
    }
    state = ReplyQuery(
      keyword: state.keyword,
      filters: Set.unmodifiable(selected),
    );
  }
}

final replyHistoryProvider = FutureProvider.autoDispose((ref) async {
  final query = ref.watch(replyQueryProvider);
  final records = await ref
      .watch(replyRepositoryProvider)
      .fetchReplies(query: query);
  final groups = <DateTime, List<ReplyRecord>>{};
  for (final record in records) {
    final date = record.createdAt.toLocal();
    (groups[DateTime(date.year, date.month, date.day)] ??= []).add(record);
  }
  return (count: records.length, groups: groups);
}, retry: (_, _) => null);

final replyDetailProvider = FutureProvider.autoDispose
    .family<ReplyRecord, String>(
      (ref, id) => ref.watch(replyRepositoryProvider).fetchReply(id),
      retry: (_, _) => null,
    );

final recentRepliesProvider = FutureProvider.autoDispose(
  (ref) => ref.watch(replyRepositoryProvider).fetchReplies(limit: 3),
  retry: (_, _) => null,
);

/// 삭제에 성공할 때만 바뀐다. 답글을 집계하는 화면이 구독해 다시 조회한다.
final replyRevisionProvider = NotifierProvider<ReplyRevision, int>(
  ReplyRevision.new,
);

class ReplyRevision extends Notifier<int> {
  @override
  int build() => 0;
  void advance() => state++;
}

/// 검색과 필터에 관계없이 남아 있는 전체 기록 수.
final replyCountProvider = FutureProvider.autoDispose((ref) async {
  ref.watch(replyRevisionProvider);
  final records = await ref.watch(replyRepositoryProvider).fetchReplies();
  return records.length;
}, retry: (_, _) => null);

final replyDeletionProvider = NotifierProvider<ReplyDeletion, bool>(
  ReplyDeletion.new,
);

class ReplyDeletion extends Notifier<bool> {
  @override
  bool build() => false;

  Future<bool> deleteOne(String id) => _delete((repo) => repo.deleteReply(id));

  Future<bool> deleteAll({required String draft}) {
    if (draft.isNotEmpty || !ref.read(replyQueryProvider).isUnrestricted) {
      return Future.value(false);
    }
    return _delete((repo) => repo.deleteAllReplies());
  }

  Future<bool> _delete(Future<void> Function(ReplyRepository) operation) async {
    if (state) return false;
    state = true;
    try {
      await operation(ref.read(replyRepositoryProvider));
      if (!ref.mounted) return false;
      ref.invalidate(replyHistoryProvider);
      ref.invalidate(recentRepliesProvider);
      // 삭제가 끝나기 전에 다시 연 상세에 지운 내용이 남지 않게 한다.
      ref.invalidate(replyDetailProvider);
      ref.read(replyRevisionProvider.notifier).advance();
      return true;
    } finally {
      if (ref.mounted) state = false;
    }
  }
}
