import 'package:flutter/material.dart';

import '../core/reply_icon.dart';
import '../core/reply_navigation.dart';
import '../core/reply_tokens.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({
    super.key,
    required this.onBack,
    required this.onNotifications,
    this.onKeyboardGuide,
    this.onCustomerSupport,
    this.onPrivacyPolicy,
    this.onTerms,
  });

  final VoidCallback onBack;
  final VoidCallback onNotifications;
  final VoidCallback? onKeyboardGuide;
  final VoidCallback? onCustomerSupport;
  final VoidCallback? onPrivacyPolicy;
  final VoidCallback? onTerms;

  @override
  Widget build(BuildContext context) {
    final groups = <List<Widget>>[
      [
        const _SettingsHeading('계정'),
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('로그인 계정', style: ReplyTextStyles.bodyMBold),
          subtitle: Text(
            'reply.cafe@example.com',
            style: ReplyTextStyles.caption.copyWith(color: ReplyColors.gray400),
          ),
          trailing: Text(
            'Kakao',
            style: ReplyTextStyles.bodyS.copyWith(color: ReplyColors.gray600),
          ),
        ),
      ],
      [
        const _SettingsHeading('도움'),
        _SettingsLink(
          label: '키보드 설정 가이드',
          subtitle: '온보딩 가이드 다시 보기',
          onTap: onKeyboardGuide,
        ),
        _SettingsLink(
          label: '고객센터',
          subtitle: '문의하기, 내 문의',
          onTap: onCustomerSupport,
        ),
      ],
      [
        const _SettingsHeading('알림'),
        _SettingsLink(label: '알림 설정', onTap: onNotifications),
      ],
      [
        const _SettingsHeading('약관 및 정책'),
        _SettingsLink(label: '개인정보 처리방침', onTap: onPrivacyPolicy),
        _SettingsLink(label: '이용약관', onTap: onTerms),
        const ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text('앱 버전', style: ReplyTextStyles.bodyMBold),
          trailing: Text('v0.1.0'),
        ),
      ],
    ];

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            ReplyTopBar(title: '설정', onBack: onBack),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(
                  horizontal: ReplySpacing.s20,
                  vertical: ReplySpacing.s12,
                ),
                children: [
                  for (final group in groups) ...[
                    ...group,
                    if (group != groups.last)
                      const Divider(height: 24, color: ReplyColors.gray100),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SettingsHeading extends StatelessWidget {
  const _SettingsHeading(this.label);

  final String label;

  @override
  Widget build(BuildContext context) => Text(
    label,
    style: ReplyTextStyles.caption.copyWith(color: ReplyColors.gray600),
  );
}

class _SettingsLink extends StatelessWidget {
  const _SettingsLink({
    required this.label,
    required this.onTap,
    this.subtitle,
  });

  final String label;
  final String? subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    title: Text(label, style: ReplyTextStyles.bodyMBold),
    subtitle: subtitle == null ? null : Text(subtitle!),
    trailing: const ReplyIcon(
      ReplyGlyph.chevron,
      size: 20,
      color: ReplyColors.gray600,
    ),
    onTap: onTap,
  );
}
