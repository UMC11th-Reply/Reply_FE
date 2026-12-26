import 'package:flutter/material.dart';

import '../core/reply_menu.dart';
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
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Column(
        children: [
          ReplyTopBar(title: '설정', onBack: onBack),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(vertical: ReplySpacing.s4),
              children: [
                const ReplyMenuSection(
                  title: '계정',
                  divider: true,
                  children: [
                    ReplyMenuRow(
                      title: '로그인 계정',
                      subtitle: 'reply.cafe@example.com',
                      detail: 'Kakao',
                      chevron: false,
                    ),
                  ],
                ),
                ReplyMenuSection(
                  title: '도움',
                  divider: true,
                  children: [
                    ReplyMenuRow(
                      title: '키보드 설정 가이드',
                      subtitle: '온보딩 가이드 다시 보기',
                      onTap: onKeyboardGuide,
                    ),
                    ReplyMenuRow(
                      title: '고객센터',
                      subtitle: '문의하기, 내 문의',
                      onTap: onCustomerSupport,
                    ),
                  ],
                ),
                ReplyMenuSection(
                  title: '알림',
                  divider: true,
                  children: [
                    ReplyMenuRow(title: '알림 설정', onTap: onNotifications),
                  ],
                ),
                ReplyMenuSection(
                  title: '약관 및 정책',
                  children: [
                    ReplyMenuRow(title: '개인정보 처리방침', onTap: onPrivacyPolicy),
                    ReplyMenuRow(title: '이용약관', onTap: onTerms),
                    const ReplyMenuRow(
                      title: '앱 버전',
                      detail: 'v0.1.0',
                      chevron: false,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
