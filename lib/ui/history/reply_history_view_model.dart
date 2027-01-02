import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/api_reply_repository.dart';
import '../../data/repositories/reply_repository.dart';
import '../../data/services/api_client.dart';
import '../../domain/models/reply_record.dart';
import '../core/app_resume.dart';

final replyRepositoryProvider = Provider<ReplyRepository>(
  (ref) => ApiReplyRepository(ref.watch(apiClientProvider)),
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
    if (word == state.keyword) return;
    state = ReplyQuery(
      keyword: word,
      filters: state.filters,
      cause: state.cause,
      period: state.period,
    );
  }

  /// [filter]가 null이면 필터를 모두 푼다.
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
      // 원인은 불만을 골랐을 때만 보인다.
      cause: selected.contains(ReplyFilter.complaint) ? state.cause : null,
      period: state.period,
    );
  }

  /// 원인은 하나만 고르고, 다시 누르면 푼다.
  void toggleCause(ReviewCause cause) => state = ReplyQuery(
    keyword: state.keyword,
    filters: state.filters,
    cause: cause == state.cause ? null : cause,
    period: state.period,
  );

  /// 리포트에서 고른 달과 원인의 불만 답글을 찾는다.
  void showComplaints(ReviewCause cause, ReplyPeriod period) =>
      state = ReplyQuery(
        filters: const {ReplyFilter.complaint},
        cause: cause,
        period: period,
      );

  /// [period]가 null이면 전체 기간을 본다.
  void showPeriod(ReplyPeriod? period) => state = ReplyQuery(
    keyword: state.keyword,
    filters: state.filters,
    cause: state.cause,
    period: period,
  );
}

final replyHistoryProvider =
    AsyncNotifierProvider.autoDispose<ReplyHistory, ReplyPage>(
      ReplyHistory.new,
      retry: (_, _) => null,
    );

/// 지금까지 받은 답글. 조건이 바뀌면 처음부터 다시 받는다.
class ReplyHistory extends AsyncNotifier<ReplyPage> {
  Future<void>? _loadingMore;

  @override
  Future<ReplyPage> build() {
    // 앞 조건으로 받던 답글은 더 기다리지 않는다.
    _loadingMore = null;
    return ref
        .watch(replyRepositoryProvider)
        .fetchReplies(query: ref.watch(replyQueryProvider));
  }

  /// 다음 답글을 이어서 받는다. 받는 중에 다시 부르면 그 결과를 함께 기다린다.
  Future<void> loadMore() async {
    final cursor = state.value?.nextCursor;
    if (state.isLoading || cursor == null) return;
    await (_loadingMore ??= _append(cursor));
  }

  Future<void> _append(String cursor) async {
    // 목록을 새로 받으면 ref가 바뀌므로, 지금 ref로 늦게 온 결과인지 가린다.
    final ref = this.ref;
    try {
      final next = await ref
          .read(replyRepositoryProvider)
          .fetchReplies(query: ref.read(replyQueryProvider), cursor: cursor);
      if (ref.mounted) state = AsyncData(state.requireValue.append(next));
    } finally {
      if (ref.mounted) _loadingMore = null;
    }
  }

  /// 목록을 다시 받지 않고 지운 답글만 빼서 보던 자리를 유지한다.
  void remove(String id) {
    if (state case AsyncData(:final value, isLoading: false)
        when value.items.any((record) => record.id == id)) {
      state = AsyncData(value.without(id));
    } else {
      // 받는 중이거나 받은 답글에 없으면 건수를 맞출 수 없어 다시 받는다.
      ref.invalidateSelf();
    }
  }
}

/// 날짜별로 묶는다. 날짜와 답글의 순서는 받은 그대로다.
Map<DateTime, List<ReplyRecord>> groupByDay(List<ReplyRecord> records) {
  final groups = <DateTime, List<ReplyRecord>>{};
  for (final record in records) {
    final date = record.createdAt.toLocal();
    (groups[DateTime(date.year, date.month, date.day)] ??= []).add(record);
  }
  return groups;
}

final replyDetailProvider = FutureProvider.autoDispose
    .family<ReplyRecord, String>(
      (ref, id) => ref.watch(replyRepositoryProvider).fetchReply(id),
      retry: (_, _) => null,
    );

/// 키보드에서 만든 답글이 보이도록 앱으로 돌아올 때마다 다시 받는다.
final recentRepliesProvider = FutureProvider.autoDispose((ref) async {
  ref.watch(appResumeProvider);
  final page = await ref.watch(replyRepositoryProvider).fetchReplies(size: 3);
  return page.items;
}, retry: (_, _) => null);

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
  ref.watch(appResumeProvider);
  ref.watch(replyRevisionProvider);
  final page = await ref.watch(replyRepositoryProvider).fetchReplies(size: 1);
  return page.totalCount;
}, retry: (_, _) => null);

final replyDeletionProvider = NotifierProvider<ReplyDeletion, bool>(
  ReplyDeletion.new,
);

class ReplyDeletion extends Notifier<bool> {
  @override
  bool build() => false;

  Future<bool> deleteOne(String id) => _delete(
    (repo) => repo.deleteReply(id),
    refreshHistory: () => ref.read(replyHistoryProvider.notifier).remove(id),
  );

  /// 검색어나 필터와 관계없이 모두 지운다. [period]가 있으면 그 기간만 지운다.
  Future<bool> deleteAll({ReplyPeriod? period}) => _delete(
    (repo) => repo.deleteAllReplies(period: period),
    refreshHistory: () => ref.invalidate(replyHistoryProvider),
  );

  Future<bool> _delete(
    Future<void> Function(ReplyRepository) operation, {
    required void Function() refreshHistory,
  }) async {
    if (state) return false;
    state = true;
    try {
      try {
        await operation(ref.read(replyRepositoryProvider));
      } on ReplyNotFound {
        // 이미 지워진 답글이면 지운 것으로 본다.
      }
      if (!ref.mounted) return false;
      if (ref.read(replyHistoryProvider.exists)) refreshHistory();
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
