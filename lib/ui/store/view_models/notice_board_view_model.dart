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

  Future<bool?> setEnabled(bool isEnabled) =>
      _commit((board) => board.copyWith(isEnabled: isEnabled));

  Future<bool?> upsert(StoreNotice notice) => _commitNotices((notices) {
    final index = notices.indexWhere((item) => item.id == notice.id);
    if (index < 0) return [...notices, notice];
    return [...notices]..[index] = notice;
  });

  Future<bool?> remove(String id) => _commitNotices(
    (notices) => [...notices.where((notice) => notice.id != id)],
  );

  /// newIndex는 옮길 공지를 뺀 목록에서의 위치다.
  Future<bool?> move(int oldIndex, int newIndex) => _commitNotices((notices) {
    final moved = [...notices];
    moved.insert(newIndex, moved.removeAt(oldIndex));
    return moved;
  });

  Future<bool?> _commitNotices(
    List<StoreNotice> Function(List<StoreNotice> notices) change,
  ) => _commit(
    (board) => board.copyWith(
      notices: _pinnedFirst(change(board.notices)),
      modifiedAt: ref.read(clockProvider)(),
    ),
  );

  List<StoreNotice> _pinnedFirst(List<StoreNotice> notices) => [
    ...notices.where((notice) => notice.isPinned),
    ...notices.where((notice) => !notice.isPinned),
  ];

  Future<bool?> _commit(NoticeBoard Function(NoticeBoard board) change) async {
    final previous = state.value;
    if (previous == null || _isSaving) return null;
    final next = change(previous);
    _isSaving = true;
    state = AsyncData(next);
    try {
      await ref.read(noticeRepositoryProvider).save(next);
      return true;
    } catch (_) {
      if (ref.mounted) state = AsyncData(previous);
      return false;
    } finally {
      _isSaving = false;
    }
  }
}

final noticeBoardViewModelProvider =
    AsyncNotifierProvider<NoticeBoardViewModel, NoticeBoard>(
      NoticeBoardViewModel.new,
      retry: (_, _) => null,
    );
