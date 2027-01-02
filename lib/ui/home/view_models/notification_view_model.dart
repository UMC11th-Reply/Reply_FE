import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/repositories/api_notification_repository.dart';
import '../../../data/repositories/notification_repository.dart';
import '../../../data/services/api_client.dart';
import '../../../domain/models/app_notification.dart';
import '../../core/app_resume.dart';

final notificationRepositoryProvider = Provider<NotificationRepository>(
  (ref) => ApiNotificationRepository(ref.watch(apiClientProvider)),
);

final notificationWindowProvider = Provider.autoDispose((ref) {
  final now = DateTime.now().toUtc();
  final timer = Timer(Duration(seconds: 60 - now.second), ref.invalidateSelf);
  ref.onDispose(timer.cancel);
  return NotificationWindow(now);
});

final notificationsProvider =
    AsyncNotifierProvider.autoDispose<
      NotificationViewModel,
      List<AppNotification>
    >(NotificationViewModel.new, retry: (_, _) => null);

final hasUnreadNotificationsProvider = Provider.autoDispose(
  (ref) =>
      ref.watch(notificationsProvider).value?.any((item) => item.unread) ??
      false,
);

/// 앞 요청이 끝나지 않아 보내지 않았으면 busy다.
enum SaveResult { success, busy, failed }

class NotificationViewModel extends AsyncNotifier<List<AppNotification>> {
  bool _saving = false;

  /// 앱을 쓰지 않는 동안 온 알림도 보이도록 앱으로 돌아올 때 다시 받는다.
  @override
  Future<List<AppNotification>> build() {
    ref.watch(appResumeProvider);
    return ref.watch(notificationRepositoryProvider).fetch();
  }

  Future<SaveResult> markRead(String id) => _save(
    (repository) => repository.markRead(id),
    (item) => item.id == id ? item.asRead() : item,
  );

  Future<SaveResult> markAllRead() {
    // 보내는 동안 받은 알림은 누르기 전에 온 것인지 알 수 없어 바꾸지 않는다.
    final ids = {...?state.value?.map((item) => item.id)};
    return _save(
      (repository) => repository.markAllRead(),
      (item) => ids.contains(item.id) ? item.asRead() : item,
    );
  }

  Future<SaveResult> delete(String id) => _save(
    (repository) => repository.delete(id),
    (item) => item.id == id ? null : item,
  );

  /// [request]에 성공하면 목록의 알림을 [change]로 바꾼다. null이면 목록에서 뺀다.
  Future<SaveResult> _save(
    Future<void> Function(NotificationRepository) request,
    AppNotification? Function(AppNotification) change,
  ) async {
    if (_saving) return SaveResult.busy;
    _saving = true;
    final before = state.value;
    try {
      await request(ref.read(notificationRepositoryProvider));
      if (!ref.mounted) return SaveResult.failed;
      // 보내는 동안 받았거나 받고 있는 목록은 서버와 다를 수 있어 다시 받는다.
      final stale = state.isLoading || !identical(state.value, before);
      state = AsyncData([for (final item in state.requireValue) ?change(item)]);
      if (stale) ref.invalidateSelf();
      return SaveResult.success;
    } catch (_) {
      return SaveResult.failed;
    } finally {
      _saving = false;
    }
  }
}
