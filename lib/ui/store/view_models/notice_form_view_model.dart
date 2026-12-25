import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/clock.dart';
import '../../../domain/models/store_notice.dart';
import 'notice_board_view_model.dart';

const noticeMaxLength = 40;

/// id가 null이면 새 공지다. recommended는 월별 리포트가 넘긴 추천 문구다.
typedef NoticeFormArgs = ({String? id, String recommended});

@immutable
class NoticeFormState {
  const NoticeFormState({
    required this.content,
    required this.isPinned,
    required this.endDate,
    required this.today,
    this.isDirty = false,
    this.isSaving = false,
    this.saveFailed = false,
  });

  final String content;
  final bool isPinned;
  final DateTime? endDate;
  final DateTime today;
  final bool isDirty;
  final bool isSaving;
  final bool saveFailed;

  bool get isEndDatePast => endDate?.isBefore(today) ?? false;

  bool get canSave {
    final length = content.trim().characters.length;
    return !isSaving &&
        length > 0 &&
        length <= noticeMaxLength &&
        (isPinned || (endDate != null && !isEndDatePast));
  }

  NoticeFormState copyWith({
    String? content,
    bool? isPinned,
    DateTime? endDate,
    DateTime? today,
    bool? isDirty,
    bool? isSaving,
    bool? saveFailed,
  }) => NoticeFormState(
    content: content ?? this.content,
    isPinned: isPinned ?? this.isPinned,
    endDate: endDate ?? this.endDate,
    today: today ?? this.today,
    isDirty: isDirty ?? this.isDirty,
    isSaving: isSaving ?? this.isSaving,
    saveFailed: saveFailed ?? this.saveFailed,
  );
}

/// 공지 목록을 불러온 뒤에 연다.
class NoticeFormViewModel extends Notifier<NoticeFormState> {
  NoticeFormViewModel(this._args);
  final NoticeFormArgs _args;

  @override
  NoticeFormState build() {
    final notice = ref
        .read(noticeBoardViewModelProvider)
        .value
        ?.notices
        .where((notice) => notice.id == _args.id)
        .firstOrNull;
    return NoticeFormState(
      content:
          notice?.content ??
          _args.recommended.characters.take(noticeMaxLength).toString(),
      isPinned: notice?.isPinned ?? false,
      endDate: notice?.endDate,
      today: _today(),
    );
  }

  DateTime _today() {
    final now = ref.read(clockProvider)();
    return DateTime(now.year, now.month, now.day);
  }

  /// 화면을 열어 둔 채 날짜가 바뀌었을 수 있어 날짜를 고르거나 저장하기 전에 맞춘다.
  void refreshToday() {
    final today = _today();
    if (today != state.today) state = state.copyWith(today: today);
  }

  void changeContent(String content) {
    if (content == state.content) return;
    _edit((state) => state.copyWith(content: content));
  }

  void changePinned(bool isPinned) =>
      _edit((state) => state.copyWith(isPinned: isPinned));

  void selectEndDate(DateTime endDate) {
    if (endDate.isBefore(state.today)) return;
    _edit((state) => state.copyWith(endDate: endDate));
  }

  void _edit(NoticeFormState Function(NoticeFormState state) change) {
    if (state.isSaving) return;
    state = change(state).copyWith(isDirty: true, saveFailed: false);
  }

  Future<bool> save() {
    if (!state.isSaving) refreshToday();
    if (!state.canSave) return Future.value(false);
    return _run(
      (board) => board.upsert(
        StoreNotice(
          id:
              _args.id ??
              'notice-${ref.read(clockProvider)().microsecondsSinceEpoch}',
          // 답글 끝에 한 줄로 붙도록 줄바꿈을 띄어쓰기로 바꾼다.
          content: state.content.trim().replaceAll(RegExp(r'\s*\n\s*'), ' '),
          isPinned: state.isPinned,
          endDate: state.isPinned ? null : state.endDate,
        ),
      ),
    );
  }

  Future<bool> delete() {
    final id = _args.id;
    if (id == null || state.isSaving) return Future.value(false);
    return _run((board) => board.remove(id));
  }

  Future<bool> _run(
    Future<bool?> Function(NoticeBoardViewModel board) action,
  ) async {
    state = state.copyWith(isSaving: true, saveFailed: false);
    final done =
        await action(ref.read(noticeBoardViewModelProvider.notifier)) ?? false;
    if (ref.mounted) {
      state = state.copyWith(isSaving: false, saveFailed: !done);
    }
    return done;
  }
}

final noticeFormViewModelProvider = NotifierProvider.autoDispose
    .family<NoticeFormViewModel, NoticeFormState, NoticeFormArgs>(
      NoticeFormViewModel.new,
    );
