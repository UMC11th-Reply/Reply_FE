import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/repositories/notification_repository.dart';
import '../../../domain/models/app_notification.dart';

final notificationWindowProvider = Provider.autoDispose((ref) {
  final now = DateTime.now().toUtc();
  final timer = Timer(Duration(seconds: 60 - now.second), ref.invalidateSelf);
  ref.onDispose(timer.cancel);
  return NotificationWindow(now);
});

final notificationsProvider =
    AsyncNotifierProvider<NotificationViewModel, List<AppNotification>>(
      NotificationViewModel.new,
      retry: (_, _) => null,
    );

final hasUnreadNotificationsProvider = Provider.autoDispose((ref) {
  final items = ref.watch(notificationsProvider).value;
  final window = ref.watch(notificationWindowProvider);
  return items?.any(window.isVisibleUnread) ?? false;
});

enum ReadResult { success, busy, failed }

class NotificationViewModel extends AsyncNotifier<List<AppNotification>> {
  bool _saving = false;

  @override
  Future<List<AppNotification>> build() async {
    final records = await ref.watch(notificationRepositoryProvider).fetch();
    return [...records]..sort((a, b) => b.occurredAt.compareTo(a.occurredAt));
  }

  Future<ReadResult> markRead(AppNotification item) =>
      _save(item.unread ? {item.id} : {}, all: false);

  Future<ReadResult> markAllRead() {
    final window = ref.read(notificationWindowProvider);
    final ids = state.requireValue
        .where(window.isVisibleUnread)
        .map((e) => e.id)
        .toSet();
    return _save(ids, all: true);
  }

  Future<ReadResult> _save(Set<String> ids, {required bool all}) async {
    if (_saving) return ReadResult.busy;
    if (ids.isEmpty) return ReadResult.success;
    _saving = true;
    try {
      final repo = ref.read(notificationRepositoryProvider);
      final at = await (all
          ? repo.markAllRead(ids)
          : repo.markRead(ids.single));
      if (!ref.mounted) return ReadResult.failed;
      state = AsyncData([
        for (final item in state.requireValue)
          ids.contains(item.id) ? item.markRead(at) : item,
      ]);
      return ReadResult.success;
    } catch (_) {
      return ReadResult.failed;
    } finally {
      _saving = false;
    }
  }
}
