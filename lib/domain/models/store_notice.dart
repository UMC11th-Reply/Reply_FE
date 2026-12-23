import 'package:flutter/foundation.dart';

@immutable
class StoreNotice {
  const StoreNotice({
    required this.id,
    required this.content,
    this.isPinned = false,
    this.endDate,
  });

  final String id;
  final String content;
  final bool isPinned;

  /// 고정한 공지는 끝나는 날이 없다.
  final DateTime? endDate;

  bool isExpired(DateTime today) =>
      endDate?.isBefore(DateTime(today.year, today.month, today.day)) ?? false;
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
