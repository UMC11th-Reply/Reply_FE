import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reply/data/repositories/api_notification_repository.dart';
import 'package:reply/domain/models/app_notification.dart';
import 'package:reply/domain/models/monthly_report.dart';

import 'fake_api.dart';

Map<String, Object?> _item(
  int id,
  String type, {
  Map<String, Object?>? target,
  String? readAt,
  String? description = '설명',
}) => {
  'id': id,
  'type': type,
  'title': '제목 $id',
  'description': description,
  'occurredAt': '2027-01-01T00:05:00+09:00',
  'readAt': readAt,
  'target': target,
};

void main() {
  late FakeApi server;
  late ApiNotificationRepository repo;

  setUp(() {
    server = FakeApi();
    repo = ApiNotificationRepository(server.dio);
  });

  test('알림의 종류와 이동할 대상을 읽는다', () async {
    server.succeed({
      'items': [
        _item(3, 'MONTHLY_REPORT', target: {'yearMonth': '2026-12'}),
        _item(2, 'FEEDBACK_ANSWER', target: {'feedbackId': 41}),
        _item(
          1,
          'CREDIT_LOW',
          description: null,
          readAt: '2027-01-01T09:00:00+09:00',
        ),
      ],
    });
    final [report, answer, credit] = await repo.fetch();
    expect(server.request.uri.path, '/api/v1/notifications');
    expect(report.type, NotificationType.monthlyReport);
    expect(report.reportMonth, const YearMonth(2026, 12));
    expect(report.occurredAt, DateTime.utc(2026, 12, 31, 15, 5));
    expect((report.id, report.title, report.unread), ('3', '제목 3', true));
    expect(answer.type, NotificationType.feedbackAnswer);
    expect(answer.feedbackId, '41');
    expect(credit.type, NotificationType.creditLow);
    expect((credit.description, credit.unread), (null, false));
    expect((credit.reportMonth, credit.feedbackId), (null, null));
  });

  test('앱이 모르는 종류는 이동하지 않는 서비스 공지처럼 보여 준다', () async {
    server.succeed({
      'items': [_item(1, 'NEW_TYPE')],
    });
    expect((await repo.fetch()).single.type, NotificationType.serviceNotice);
  });

  test('읽음과 삭제를 서버에 알린다', () async {
    server.succeed(null);
    for (final (request, method, path) in [
      (() => repo.markRead('7'), 'PATCH', '/7/read'),
      (repo.markAllRead, 'PATCH', '/read-all'),
      (() => repo.delete('7'), 'DELETE', '/7'),
    ]) {
      await request();
      expect(server.request.method, method);
      expect(server.request.uri.path, '/api/v1/notifications$path');
      expect(server.request.data, isNull);
    }
  });

  test('이미 지운 알림이면 성공으로 보고, 그 밖의 실패는 알린다', () async {
    final requests = [() => repo.markRead('7'), () => repo.delete('7')];
    server.fail(404, 'NOTIFICATION_NOT_FOUND');
    for (final request in requests) {
      await request();
    }
    // 코드가 다른 404는 잘못된 주소일 수 있다.
    server.fail(404, 'COMMON_NOT_FOUND');
    for (final request in requests) {
      await expectLater(request(), throwsA(isA<DioException>()));
    }
  });
}
