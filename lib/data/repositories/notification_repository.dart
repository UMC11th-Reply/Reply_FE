import '../../domain/models/app_notification.dart';

abstract interface class NotificationRepository {
  /// 최근 한 달의 알림을 최신순으로 준다.
  Future<List<AppNotification>> fetch();

  Future<void> markRead(String id);

  /// 서버가 요청을 받은 때까지 온 알림을 모두 읽은 것으로 바꾼다.
  Future<void> markAllRead();

  Future<void> delete(String id);
}
