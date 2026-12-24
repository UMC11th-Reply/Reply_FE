import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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

  void setEnabled(bool enabled) {
    state = (enabled: enabled, categories: state.categories);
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
                children: [
                  _NotificationSwitch(
                    label: '전체 알림',
                    value: preferences.enabled,
                    onChanged: actions.setEnabled,
                  ),
                  const Divider(
                    height: 12,
                    thickness: 12,
                    color: ReplyColors.gray100,
                  ),
                  for (final category in _NotificationCategory.values)
                    _NotificationSwitch(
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

class _NotificationSwitch extends StatelessWidget {
  const _NotificationSwitch({
    required this.label,
    required this.value,
    required this.onChanged,
    this.description,
  });

  final String label;
  final bool value;
  final ValueChanged<bool>? onChanged;
  final String? description;

  @override
  Widget build(BuildContext context) {
    final onChanged = this.onChanged;
    final description = this.description;

    return MergeSemantics(
      child: Semantics(
        toggled: value,
        enabled: onChanged != null,
        child: InkWell(
          onTap: onChanged == null ? null : () => onChanged(!value),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: ReplySpacing.s20,
              vertical: ReplySpacing.s14,
            ),
            child: Row(
              spacing: ReplySpacing.s12,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: ReplySpacing.s2,
                    children: [
                      Text(label, style: ReplyTextStyles.bodyMMedium),
                      if (description != null)
                        Text(
                          description,
                          style: ReplyTextStyles.caption.copyWith(
                            color: ReplyColors.gray400,
                          ),
                        ),
                    ],
                  ),
                ),
                SizedBox(
                  width: 48,
                  height: 28,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      // The exported image includes a shadow outside the track.
                      Positioned(
                        left: value ? 0 : -1,
                        top: 0,
                        width: 49,
                        height: 30,
                        child: Image.asset(
                          value
                              ? 'assets/ui/notification_on.png'
                              : 'assets/ui/notification_off.png',
                          excludeFromSemantics: true,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
