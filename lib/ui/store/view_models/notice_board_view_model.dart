import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/clock.dart';
import '../../../data/repositories/notice_repository.dart';
import '../../../domain/models/store_notice.dart';

/// 홈과 공지 편집 화면이 함께 보는 공지 목록.
///
/// 바꾸는 함수는 저장했으면 true, 실패해 되돌렸으면 false,
/// 앞선 저장이 끝나지 않아 무시했으면 null을 돌려준다.
class NoticeBoardViewModel extends AsyncNotifier<NoticeBoard> {
  bool _isSaving = false;

  @override
  Future<NoticeBoard> build() => ref.watch(noticeRepositoryProvider).fetch();

  Future<bool?> setEnabled(bool isEnabled) => _commit(
    (board) => board.copyWith(isEnabled: isEnabled),
    (repository, _) => repository.setEnabled(isEnabled),
  );

  Future<bool?> remove(int id) => _commit(
    (board) =>
        _changed(board, [...board.notices.where((notice) => notice.id != id)]),
    (repository, _) => repository.remove(id),
  );

  /// 두 위치는 화면에 보이는 순서로 세고, newIndex는 옮길 공지를 뺀 목록에서의 위치다.
  Future<bool?> move(int oldIndex, int newIndex) => _commit(
    (board) {
      final moved = board.orderedOn(ref.read(todayProvider));
      moved.insert(newIndex, moved.removeAt(oldIndex));
      return _changed(board, moved);
    },
    (repository, next) =>
        repository.reorder([for (final notice in next.notices) notice.id]),
  );

  Future<bool?> add(StoreNotice notice) =>
      _register((repository, notices) async {
        try {
          return [...notices, await repository.add(notice)];
        } on NoticeBoardOutdated {
          // 저장은 됐는데 응답만 늦었으면 다시 등록해 두 개가 되지 않게 한다.
          final ids = {for (final item in notices) item.id};
          final latest = (await repository.fetch()).notices;
          if (latest.any(
            (item) => !ids.contains(item.id) && item.content == notice.content,
          )) {
            return latest;
          }
          rethrow;
        }
      });

  Future<bool?> edit(StoreNotice notice) => _register((
    repository,
    notices,
  ) async {
    await repository.update(notice);
    return [for (final item in notices) item.id == notice.id ? notice : item];
  });

  NoticeBoard _changed(NoticeBoard board, List<StoreNotice> notices) =>
      board.copyWith(notices: notices, modifiedAt: ref.read(clockProvider)());

  /// 화면을 먼저 바꾸고 저장한다. 실패하면 되돌린다.
  Future<bool?> _commit(
    NoticeBoard Function(NoticeBoard board) change,
    Future<void> Function(NoticeRepository repository, NoticeBoard next) save,
  ) => _save((repository, board) async {
    final next = change(board);
    state = AsyncData(next);
    await save(repository, next);
    return next;
  });

  /// 저장한 뒤 서버가 정한 번호와 순서로 다시 불러온다.
  Future<bool?> _register(
    Future<List<StoreNotice>> Function(
      NoticeRepository repository,
      List<StoreNotice> notices,
    )
    save,
  ) => _save((repository, board) async {
    final notices = await save(repository, board.notices);
    return ref.mounted
        ? await _latestOr(_changed(board, notices), repository)
        : board;
  });

  Future<bool?> _save(
    Future<NoticeBoard> Function(NoticeRepository repository, NoticeBoard board)
    action,
  ) async {
    final previous = state.value;
    if (previous == null || _isSaving) return null;
    final repository = ref.read(noticeRepositoryProvider);
    _isSaving = true;
    try {
      final next = await action(repository, previous);
      if (ref.mounted) state = AsyncData(next);
      return true;
    } catch (error) {
      if (ref.mounted) state = AsyncData(previous);
      if (error is NoticeBoardOutdated) {
        final latest = await _latestOr(previous, repository);
        if (ref.mounted) state = AsyncData(latest);
      }
      return false;
    } finally {
      _isSaving = false;
    }
  }

  Future<NoticeBoard> _latestOr(
    NoticeBoard fallback,
    NoticeRepository repository,
  ) async {
    try {
      return await repository.fetch();
    } catch (_) {
      return fallback;
    }
  }
}

final noticeBoardViewModelProvider =
    AsyncNotifierProvider.autoDispose<NoticeBoardViewModel, NoticeBoard>(
      NoticeBoardViewModel.new,
      retry: (_, _) => null,
    );
