import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/models/app_notification.dart';

final notificationRepositoryProvider = Provider<NotificationRepository>(
  (ref) => MockNotificationRepository.sample(DateTime.now().toUtc()),
);

abstract interface class NotificationRepository {
  Future<List<AppNotification>> fetch();
  Future<DateTime> markRead(String id);
  Future<DateTime> markAllRead(Set<String> ids);
}

class MockNotificationRepository implements NotificationRepository {
  MockNotificationRepository(List<AppNotification> items)
    : _items = List.of(items);
  final List<AppNotification> _items;

  factory MockNotificationRepository.sample(DateTime now) {
    final today = koreaDate(now);
    final month = DateTime(today.year, today.month - 1);
    final midnight = today.subtract(const Duration(hours: 9));
    final yesterday = now.subtract(const Duration(days: 1));
    final refill = DateTime.utc(
      today.year,
      today.month,
      1,
    ).subtract(const Duration(hours: 9));
    final reward = now.subtract(const Duration(hours: 2));
    return MockNotificationRepository([
      AppNotification(
        id: 'report',
        type: NotificationType.monthlyReport,
        title: '${month.month}월 리포트가 도착했어요',
        description: '한 달 동안 받은 칭찬과 아쉬운 점을 확인해 보세요',
        occurredAt: now,
        reportMonth: month,
      ),
      AppNotification(
        id: 'reward',
        type: NotificationType.adReward,
        title: 'AI 답글 5회를 받았어요',
        description: '광고 보상이 들어왔어요. 지금 남은 답글은 21회예요',
        occurredAt: reward.isBefore(midnight) ? midnight : reward,
      ),
      AppNotification(
        id: 'notice',
        type: NotificationType.noticeExpired,
        title: '공지 기간이 끝났어요',
        description: '‘${today.month}월 첫 주 포장 할인’ 공지를 답글에서 뺐어요',
        occurredAt: yesterday,
        readAt: yesterday,
      ),
      AppNotification(
        id: 'refill',
        type: NotificationType.monthlyRefill,
        title: '${today.month}월 AI 답글 30회가 채워졌어요',
        description: '매월 1일 0시에 다시 채워져요',
        occurredAt: refill,
        readAt: refill,
      ),
    ]);
  }

  @override
  Future<List<AppNotification>> fetch() async => List.unmodifiable(_items);

  @override
  Future<DateTime> markRead(String id) async => _mark({id});

  @override
  Future<DateTime> markAllRead(Set<String> ids) async => _mark(ids);

  DateTime _mark(Set<String> ids) {
    if (!_items.map((item) => item.id).toSet().containsAll(ids)) {
      throw StateError('알림을 찾을 수 없습니다.');
    }
    final at = DateTime.now().toUtc();
    for (var i = 0; i < _items.length; i++) {
      if (ids.contains(_items[i].id)) _items[i] = _items[i].markRead(at);
    }
    return at;
  }
}
