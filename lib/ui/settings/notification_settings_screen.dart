import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/reply_menu.dart';
import '../core/reply_navigation.dart';
import '../core/reply_tokens.dart';

enum _NotificationCategory {
  credit('크레딧', '3건 이하, 소진, 충전 완료'),
  service('서비스 공지', '업데이트, 점검, 이벤트'),
  report('월간 리포트', '매월 1일 지난달 리포트');

  const _NotificationCategory(this.label, this.description);

  final String label;
  final String description;
}

typedef _NotificationPreferences = ({
  bool enabled,
  Set<_NotificationCategory> categories,
});

final _preferencesProvider =
    NotifierProvider<_PreferencesNotifier, _NotificationPreferences>(
      _PreferencesNotifier.new,
    );

class _PreferencesNotifier extends Notifier<_NotificationPreferences> {
  @override
  _NotificationPreferences build() => (
    enabled: true,
    categories: const {
      _NotificationCategory.credit,
      _NotificationCategory.report,
    },
  );

  /// 전체 알림을 켜면 아래 알림도 모두 켠다.
  void setEnabled(bool enabled) {
    state = (
      enabled: enabled,
      categories: enabled
          ? _NotificationCategory.values.toSet()
          : state.categories,
    );
  }

  void setCategory(_NotificationCategory category, bool enabled) {
    final categories = {...state.categories};
    if (enabled) {
      categories.add(category);
    } else {
      categories.remove(category);
    }
    state = (enabled: state.enabled, categories: categories);
  }
}

class NotificationSettingsScreen extends ConsumerWidget {
  const NotificationSettingsScreen({super.key, required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final preferences = ref.watch(_preferencesProvider);
    final actions = ref.read(_preferencesProvider.notifier);

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            ReplyTopBar(title: '알림 설정', onBack: onBack),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(vertical: ReplySpacing.s8),
                children: [
                  ReplySwitchRow(
                    label: '전체 알림',
                    value: preferences.enabled,
                    onChanged: actions.setEnabled,
                  ),
                  const SizedBox(height: ReplySpacing.s8),
                  const Divider(
                    height: 13,
                    thickness: 13,
                    color: ReplyColors.gray100,
                  ),
                  const SizedBox(height: ReplySpacing.s16),
                  for (final category in _NotificationCategory.values)
                    ReplySwitchRow(
                      label: category.label,
                      description: category.description,
                      value:
                          preferences.enabled &&
                          preferences.categories.contains(category),
                      onChanged: preferences.enabled
                          ? (value) => actions.setCategory(category, value)
                          : null,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
