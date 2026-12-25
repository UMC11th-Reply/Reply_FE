import 'dart:math' as math;

enum NotificationType {
  monthlyReport,
  adReward,
  noticeExpired,
  monthlyRefill,
  creditLow,
  creditExhausted,
  serviceNotice,
}

class AppNotification {
  const AppNotification({
    required this.id,
    required this.type,
    required this.title,
    required this.description,
    required this.occurredAt,
    this.readAt,
    this.reportMonth,
  });

  final String id;
  final NotificationType type;
  final String title;
  final String description;
  final DateTime occurredAt;
  final DateTime? readAt;
  final DateTime? reportMonth;

  bool get unread => readAt == null;

  AppNotification markRead(DateTime at) => AppNotification(
    id: id,
    type: type,
    title: title,
    description: description,
    occurredAt: occurredAt,
    readAt: readAt ?? at,
    reportMonth: reportMonth,
  );
}

// 기기 시간대와 관계없이 한국 달력 날짜를 비교한다.
DateTime koreaDate(DateTime instant) {
  final kst = instant.toUtc().add(const Duration(hours: 9));
  return DateTime.utc(kst.year, kst.month, kst.day);
}

enum NotificationGroup { today, previousWeek, older }

class NotificationWindow {
  NotificationWindow(this.now) : today = koreaDate(now);

  static const recentDays = 7;
  final DateTime now;
  final DateTime today;

  // 지난달에 같은 일자가 없으면 말일부터 포함한다.
  late final DateTime _firstDate = DateTime.utc(
    today.year,
    today.month - 1,
    math.min(today.day, DateTime.utc(today.year, today.month, 0).day),
  );

  NotificationGroup? groupOf(AppNotification item) {
    final date = koreaDate(item.occurredAt);
    if (item.occurredAt.isAfter(now) || date.isBefore(_firstDate)) return null;
    final days = today.difference(date).inDays;
    if (days == 0) return NotificationGroup.today;
    // 오늘이 0일째이므로 최근 7일은 KST 기준 0~6일 전이다.
    if (days < recentDays) return NotificationGroup.previousWeek;
    return NotificationGroup.older;
  }

  bool isRecentUnread(AppNotification item) {
    if (!item.unread) return false;
    final group = groupOf(item);
    return group == NotificationGroup.today ||
        group == NotificationGroup.previousWeek;
  }

  String timeLabel(AppNotification item) {
    final date = koreaDate(item.occurredAt);
    if (date != today) return '${date.month}월 ${date.day}일';
    final elapsed = now.difference(item.occurredAt);
    if (elapsed.inMinutes < 1) return '방금 전';
    if (elapsed.inHours < 1) return '${elapsed.inMinutes}분 전';
    return '${elapsed.inHours}시간 전';
  }
}
