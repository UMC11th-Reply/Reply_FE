import 'package:flutter/foundation.dart';

/// 끝난 공지까지 합쳐 등록할 수 있는 개수.
const noticeMaxCount = 10;
const pinnedNoticeMaxCount = 3;

enum NoticeStatus {
  ongoing('진행 중'),
  scheduled('예정'),
  ended('종료');

  const NoticeStatus(this.label);
  final String label;
}

/// 답글에 넣는 방식.
enum NoticeInsertion {
  whenRelated('관련 있을 때만'),

  /// 끝난 공지를 빼고 한 공지에만 설정할 수 있다.
  everyReply('모든 답글에');

  const NoticeInsertion(this.label);
  final String label;
}

@immutable
class StoreNotice {
  const StoreNotice({
    required this.id,
    required this.content,
    this.insertion = NoticeInsertion.whenRelated,
    this.isPinned = false,
    this.startDate,
    this.endDate,
  });

  /// 아직 등록하지 않은 공지의 번호.
  static const unsavedId = 0;

  /// 등록한 순서대로 커지는 번호. 서버가 정한다.
  final int id;
  final String content;
  final NoticeInsertion insertion;
  final bool isPinned;

  /// 고정한 공지는 시작하는 날과 끝나는 날이 없다.
  final DateTime? startDate;
  final DateTime? endDate;

  StoreNotice withId(int id) => StoreNotice(
    id: id,
    content: content,
    insertion: insertion,
    isPinned: isPinned,
    startDate: startDate,
    endDate: endDate,
  );

  /// today는 시각을 뺀 날짜다.
  NoticeStatus statusOn(DateTime today) {
    if (isPinned) return NoticeStatus.ongoing;
    if (endDate?.isBefore(today) ?? false) return NoticeStatus.ended;
    if (startDate?.isAfter(today) ?? false) return NoticeStatus.scheduled;
    return NoticeStatus.ongoing;
  }
}

@immutable
class NoticeBoard {
  const NoticeBoard({
    this.isEnabled = true,
    this.notices = const [],
    this.modifiedAt,
  });

  /// 꺼도 등록한 공지는 그대로 남는다.
  final bool isEnabled;
  final List<StoreNotice> notices;
  final DateTime? modifiedAt;

  bool get isFull => notices.length >= noticeMaxCount;

  /// 화면에 보여 줄 순서. 고정한 공지가 맨 위, 끝난 공지는 최근에 끝난 순서로 맨 아래다.
  List<StoreNotice> orderedOn(DateTime today) {
    bool isEnded(StoreNotice notice) =>
        notice.statusOn(today) == NoticeStatus.ended;
    return [
      ...notices.where((notice) => notice.isPinned),
      ...notices.where((notice) => !notice.isPinned && !isEnded(notice)),
      ...notices.where(isEnded).toList()
        ..sort((a, b) => b.endDate!.compareTo(a.endDate!)),
    ];
  }

  /// 상태와 상관없이 최근에 등록한 순서.
  List<StoreNotice> get newestFirst =>
      [...notices]..sort((a, b) => b.id.compareTo(a.id));

  /// 홈에 보여 줄 공지. 최근에 등록한 [count]개 안에서 고정한 공지를 맨 위에 둔다.
  List<StoreNotice> recentForHome(int count) {
    final recent = newestFirst.take(count);
    return [
      ...recent.where((notice) => notice.isPinned),
      ...recent.where((notice) => !notice.isPinned),
    ];
  }

  /// id 말고 다른 공지가 고정 개수를 다 채우지 않았는지.
  bool canPin(int? id) =>
      notices.where((notice) => notice.isPinned && notice.id != id).length <
      pinnedNoticeMaxCount;

  /// id 말고 '모든 답글에'로 설정한 공지가 없는지. 끝난 공지는 세지 않는다.
  bool canInsertInEveryReply(int? id, DateTime today) => !notices.any(
    (notice) =>
        notice.id != id &&
        notice.insertion == NoticeInsertion.everyReply &&
        notice.statusOn(today) != NoticeStatus.ended,
  );

  NoticeBoard copyWith({
    bool? isEnabled,
    List<StoreNotice>? notices,
    DateTime? modifiedAt,
  }) => NoticeBoard(
    isEnabled: isEnabled ?? this.isEnabled,
    notices: notices ?? this.notices,
    modifiedAt: modifiedAt ?? this.modifiedAt,
  );
}
