import 'monthly_report.dart';

/// 이름은 서버 코드와 같다.
enum NotificationType {
  monthlyReport,
  adReward,
  monthlyRefill,
  creditLow,
  creditExhausted,
  noticeExpired,
  serviceNotice,
  feedbackAnswer,
}

class AppNotification {
  const AppNotification({
    required this.id,
    required this.type,
    required this.title,
    required this.occurredAt,
    required this.unread,
    this.description,
    this.reportMonth,
    this.feedbackId,
  });

  final String id;
  final NotificationType type;
  final String title;
  final String? description;
  final DateTime occurredAt;
  final bool unread;

  /// 리포트 알림으로 여는 달.
  final YearMonth? reportMonth;

  /// 답변 알림으로 여는 문의.
  final String? feedbackId;

  AppNotification asRead() => AppNotification(
    id: id,
    type: type,
    title: title,
    description: description,
    occurredAt: occurredAt,
    unread: false,
    reportMonth: reportMonth,
    feedbackId: feedbackId,
  );
}

/// 알림을 오늘과 이전으로 나누고 받은 때를 적는 기준.
/// 기기 시간대와 관계없이 한국 날짜를 비교한다.
class NotificationWindow {
  NotificationWindow(this.now) : _today = _koreaDate(now);

  final DateTime now;
  final DateTime _today;

  static DateTime _koreaDate(DateTime instant) {
    final korea = toKoreaTime(instant);
    return DateTime.utc(korea.year, korea.month, korea.day);
  }

  /// 기기 시계가 늦어 아직 오지 않은 시각으로 보여도 오늘 온 알림으로 본다.
  bool isToday(AppNotification item) =>
      !_koreaDate(item.occurredAt).isBefore(_today);

  String timeLabel(AppNotification item) {
    if (!isToday(item)) {
      final date = _koreaDate(item.occurredAt);
      return '${date.month}월 ${date.day}일';
    }
    final elapsed = now.difference(item.occurredAt);
    if (elapsed.inMinutes < 1) return '방금 전';
    if (elapsed.inHours < 1) return '${elapsed.inMinutes}분 전';
    return '${elapsed.inHours}시간 전';
  }
}
