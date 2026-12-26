import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/clock.dart';
import '../../../domain/models/store_notice.dart';
import 'notice_board_view_model.dart';

const noticeMaxLength = 40;

/// id가 null이면 새 공지다. recommended는 월별 리포트가 넘긴 추천 문구다.
typedef NoticeFormArgs = ({String? id, String recommended});

typedef NoticePeriod = ({DateTime start, DateTime end});

@immutable
class NoticeFormState {
  const NoticeFormState({
    required this.content,
    required this.insertion,
    required this.isPinned,
    required this.startDate,
    required this.endDate,
    required this.today,
    this.savedPeriod,
    this.wasEnded = false,
    this.isDirty = false,
    this.isSaving = false,
    this.saveFailed = false,
  });

  final String content;
  final NoticeInsertion insertion;
  final bool isPinned;
  final DateTime startDate;
  final DateTime? endDate;
  final DateTime today;

  /// 수정하기 전에 저장돼 있던 기간. 새 공지이거나 고정한 공지면 null이다.
  final NoticePeriod? savedPeriod;

  /// 끝난 공지를 다시 등록하는 중인지.
  final bool wasEnded;
  final bool isDirty;
  final bool isSaving;
  final bool saveFailed;

  bool get isEndDatePast => endDate?.isBefore(today) ?? false;

  /// 끝난 공지의 날짜를 아직 새로 정하지 않았는지.
  bool get isEndedPeriod =>
      wasEnded &&
      startDate == savedPeriod?.start &&
      endDate == savedPeriod?.end;

  /// 이미 시작한 공지는 시작하는 날을 바꾸지 않으면 지난 날짜여도 그대로 둔다.
  bool get _canStartOnDate =>
      !startDate.isBefore(today) ||
      (!wasEnded && startDate == savedPeriod?.start);

  bool get _hasValidPeriod {
    final endDate = this.endDate;
    return endDate != null &&
        !endDate.isBefore(startDate) &&
        !isEndDatePast &&
        _canStartOnDate;
  }

  bool get canSave {
    final length = content.trim().characters.length;
    return !isSaving &&
        length > 0 &&
        length <= noticeMaxLength &&
        (isPinned || _hasValidPeriod);
  }

  NoticeFormState copyWith({
    String? content,
    NoticeInsertion? insertion,
    bool? isPinned,
    DateTime? startDate,
    DateTime? endDate,
    DateTime? today,
    bool? isDirty,
    bool? isSaving,
    bool? saveFailed,
  }) => NoticeFormState(
    content: content ?? this.content,
    insertion: insertion ?? this.insertion,
    isPinned: isPinned ?? this.isPinned,
    startDate: startDate ?? this.startDate,
    endDate: endDate ?? this.endDate,
    today: today ?? this.today,
    savedPeriod: savedPeriod,
    wasEnded: wasEnded,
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
    final today = _today();
    final notice = _board?.notices
        .where((notice) => notice.id == _args.id)
        .firstOrNull;
    return NoticeFormState(
      content:
          notice?.content ??
          _args.recommended.characters.take(noticeMaxLength).toString(),
      insertion: notice?.insertion ?? NoticeInsertion.whenRelated,
      isPinned: notice?.isPinned ?? false,
      startDate: notice?.startDate ?? today,
      endDate: notice?.endDate,
      today: today,
      savedPeriod: switch ((notice?.startDate, notice?.endDate)) {
        (final start?, final end?) => (start: start, end: end),
        _ => null,
      },
      wasEnded: notice?.statusOn(today) == NoticeStatus.ended,
    );
  }

  NoticeBoard? get _board => ref.read(noticeBoardViewModelProvider).value;

  DateTime _today() {
    final now = ref.read(clockProvider)();
    return DateTime(now.year, now.month, now.day);
  }

  /// 화면을 열어 둔 채 날짜가 바뀌었을 수 있어 날짜를 고르거나 저장하기 전에 맞춘다.
  void refreshToday() {
    final today = _today();
    if (today == state.today) return;
    state = state.copyWith(today: today);
    // 오늘부터 보이기로 한 공지는 하루가 지나면 새 오늘부터 보이게 한다.
    if (!state.isEndDatePast && !state._canStartOnDate) {
      state = state.copyWith(startDate: today);
    }
  }

  void changeContent(String content) {
    if (content == state.content) return;
    _edit((state) => state.copyWith(content: content));
  }

  /// 고정할 수 있는 개수를 넘으면 바꾸지 않고 false를 돌려준다.
  bool changePinned(bool isPinned) {
    if (isPinned && !(_board?.canPin(_args.id) ?? true)) return false;
    _edit((state) => state.copyWith(isPinned: isPinned));
    return true;
  }

  /// 다른 공지가 이미 '모든 답글에'면 바꾸지 않고 false를 돌려준다.
  bool changeInsertion(NoticeInsertion insertion) {
    refreshToday();
    if (!_canUse(insertion)) return false;
    if (insertion != state.insertion) {
      _edit((state) => state.copyWith(insertion: insertion));
    }
    return true;
  }

  /// 끝난 공지는 '모든 답글에'인 채로 남아 있어 다시 등록하기 전에도 확인한다.
  bool checkInsertion() {
    refreshToday();
    return _canUse(state.insertion);
  }

  bool _canUse(NoticeInsertion insertion) =>
      insertion != NoticeInsertion.everyReply ||
      (_board?.canInsertInEveryReply(_args.id, state.today) ?? true);

  void selectPeriod(NoticePeriod period) => _edit(
    (state) => state.copyWith(startDate: period.start, endDate: period.end),
  );

  void _edit(NoticeFormState Function(NoticeFormState state) change) {
    if (state.isSaving) return;
    state = change(state).copyWith(isDirty: true, saveFailed: false);
  }

  Future<bool> save() {
    if (state.isSaving || !checkInsertion() || !state.canSave) {
      return Future.value(false);
    }
    return _run(
      (board) => board.upsert(
        StoreNotice(
          id:
              _args.id ??
              'notice-${ref.read(clockProvider)().microsecondsSinceEpoch}',
          // 답글 끝에 한 줄로 붙도록 줄바꿈을 띄어쓰기로 바꾼다.
          content: state.content.trim().replaceAll(RegExp(r'\s*\n\s*'), ' '),
          insertion: state.insertion,
          isPinned: state.isPinned,
          startDate: state.isPinned ? null : state.startDate,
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
