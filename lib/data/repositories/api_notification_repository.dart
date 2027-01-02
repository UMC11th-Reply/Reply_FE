import 'package:dio/dio.dart';

import '../../domain/models/app_notification.dart';
import '../../domain/models/monthly_report.dart';
import '../services/api_response.dart';
import 'notification_repository.dart';

class ApiNotificationRepository implements NotificationRepository {
  /// [_dio]는 로그인 토큰을 붙이는 통신이다.
  const ApiNotificationRepository(this._dio);

  static const _path = '/api/v1/notifications';

  final Dio _dio;

  @override
  Future<List<AppNotification>> fetch() async => [
    for (final item in (await _dio.getData(_path)).list('items'))
      _notification(item),
  ];

  @override
  Future<void> markRead(String id) =>
      _ignoreDeleted(_dio.patch<void>('$_path/$id/read'));

  @override
  Future<void> markAllRead() => _dio.patch<void>('$_path/read-all');

  @override
  Future<void> delete(String id) =>
      _ignoreDeleted(_dio.delete<void>('$_path/$id'));

  /// 다른 기기에서 이미 지운 알림이면 더 할 일이 없어 성공으로 본다.
  static Future<void> _ignoreDeleted(Future<void> request) async {
    try {
      await request;
    } on DioException catch (error) {
      if (error.code != 'NOTIFICATION_NOT_FOUND') rethrow;
    }
  }

  static AppNotification _notification(Json json) {
    final target = json['target'] as Json? ?? const {};
    return AppNotification(
      id: '${json['id']}',
      // 앱이 모르는 종류는 이동 없이 내용만 보여 준다.
      type:
          fromCode(NotificationType.values, json['type']) ??
          NotificationType.serviceNotice,
      title: json['title'] as String,
      description: json['description'] as String?,
      occurredAt: DateTime.parse(json['occurredAt'] as String),
      unread: json['readAt'] == null,
      reportMonth: YearMonth.tryParse('${target['yearMonth']}'),
      feedbackId: target['feedbackId']?.toString(),
    );
  }
}
