import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:reply/ui/tone/views/tone_management_screen.dart';

import '../domain/models/feedback.dart';
import '../domain/models/monthly_report.dart';
import '../ui/core/reply_navigation.dart';
import '../ui/core/reply_theme.dart';
import '../ui/core/reply_tokens.dart';
import '../ui/feedback/views/customer_support_screen.dart';
import '../ui/feedback/views/feedback_detail_screen.dart';
import '../ui/feedback/views/feedback_form_screen.dart';
import '../ui/feedback/views/my_feedback_screen.dart';
import '../ui/history/reply_detail_screen.dart';
import '../ui/history/reply_history_screen.dart';
import '../ui/history/reply_history_view_model.dart';
import '../ui/home/home_screen.dart';
import '../ui/my/my_screen.dart';
import '../ui/onboarding/views/onboarding_store_screen.dart';
import '../ui/report/views/monthly_report_screen.dart';
import '../ui/report/widgets/report_arrival_listener.dart';
import '../ui/settings/account_confirmation.dart';
import '../ui/settings/legal_document_preview.dart';
import '../ui/settings/legal_document_screen.dart';
import '../ui/settings/notification_settings_screen.dart';
import '../ui/settings/settings_screen.dart';
import '../ui/store/views/banned_words_screen.dart';
import '../ui/store/views/reward_policy_screen.dart';
import '../ui/store/views/store_menu_screen.dart';
import '../ui/store/views/store_profile_screen.dart';

final _router = GoRouter(
  routes: [
    GoRoute(path: '/replies', builder: (_, _) => const ReplyHistoryScreen()),
    GoRoute(
      path: '/replies/:replyId',
      builder: (_, state) =>
          ReplyDetailScreen(replyId: state.pathParameters['replyId']!),
    ),
    GoRoute(
      path: '/reports/:yearMonth',
      builder: (context, state) => MonthlyReportScreen(
        // 잘못된 연월로 들어오면 최신 리포트를 연다.
        initialMonth: YearMonth.tryParse(state.pathParameters['yearMonth']!),
        showImprovement: true,
        onBack: () => _popOrGo(context, '/'),
      ),
    ),
    ShellRoute(
      builder: (context, state, child) => Scaffold(
        // 하단 탭이 내용 위에 떠 있도록 본문을 화면 끝까지 넓힌다.
        // 탭 높이는 MediaQuery의 아래쪽 padding으로 각 화면에 전달된다.
        extendBody: true,
        body: SafeArea(bottom: false, child: child),
        bottomNavigationBar: SafeArea(
          top: false,
          minimum: const EdgeInsets.only(bottom: ReplySpacing.s20),
          child: ReplyBottomNavigation(
            selectedTab: state.uri.path == '/my' ? ReplyTab.my : ReplyTab.home,
            onTabSelected: (tab) =>
                context.go(tab == ReplyTab.home ? '/' : '/my'),
          ),
        ),
      ),
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) {
            void open(YearMonth month) => context.push('/reports/$month');
            return ReportArrivalListener(
              onOpenReport: open,
              child: HomeScreen(onReport: open),
            );
          },
        ),
        GoRoute(
          path: '/my',
          builder: (context, state) => Consumer(
            builder: (context, ref, _) {
              // 조회 중이거나 실패하면 잘못된 건수 대신 비워 둔다.
              final count = ref.watch(replyCountProvider).value;
              return MyScreen(
                historySummary: count == null ? '' : '$count건',
                onSettings: () => context.push('/my/settings'),
                destinations: {
                  MyDestination.storeProfile: () =>
                      context.push('/my/store-profile'),
                  MyDestination.menu: () => context.push('/my/store-menus'),
                  MyDestination.rewards: () =>
                      context.push('/my/reward-policy'),
                  MyDestination.report: () => context.push('/my/reports'),
                  MyDestination.history: () => context.push('/replies'),
                  MyDestination.blockedWords: () =>
                      context.push('/my/banned-words'),
                  MyDestination.logout: () =>
                      showAccountConfirmation(context, AccountAction.logout),
                  MyDestination.withdrawal: () => showAccountConfirmation(
                    context,
                    AccountAction.withdrawal,
                  ),
                  MyDestination.tone: () => context.push('/my/tone'),
                },
              );
            },
          ),
        ),
      ],
    ),
    GoRoute(
      path: '/onboarding/store',
      builder: (context, state) =>
          OnboardingStoreScreen(onFinished: () => context.go('/')),
    ),
    GoRoute(
      path: '/my/store-profile',
      builder: (context, state) => const StoreProfileScreen(),
    ),
    GoRoute(
      path: '/my/store-menus',
      builder: (context, state) => const StoreMenuScreen(),
    ),
    GoRoute(
      path: '/my/reward-policy',
      builder: (context, state) => const RewardPolicyScreen(),
    ),
    GoRoute(
      path: '/my/banned-words',
      builder: (context, state) =>
          BannedWordsScreen(onBack: () => _popOrGo(context, '/my')),
    ),
    GoRoute(
      path: '/my/reports',
      builder: (context, state) =>
          MonthlyReportScreen(onBack: () => _popOrGo(context, '/my')),
    ),
    GoRoute(
      path: '/my/settings',
      builder: (context, state) => SettingsScreen(
        onBack: () => _popOrGo(context, '/my'),
        onCustomerSupport: () => context.push(CustomerSupportScreen.path),
        onNotifications: () => context.push('/my/settings/notifications'),
        onPrivacyPolicy: () => context.push('/my/settings/privacy-policy'),
        onTerms: () => context.push('/my/settings/terms'),
      ),
      routes: [
        GoRoute(
          path: 'support',
          builder: (_, _) => const CustomerSupportScreen(),
          routes: [
            GoRoute(
              path: 'new/:type',
              redirect: (_, state) =>
                  FeedbackType.values.asNameMap().containsKey(
                    state.pathParameters['type'],
                  )
                  ? null
                  : CustomerSupportScreen.path,
              builder: (_, state) => FeedbackFormScreen(
                key: ValueKey(state.pathParameters['type']),
                type: FeedbackType.values.byName(state.pathParameters['type']!),
              ),
            ),
            GoRoute(
              path: 'inquiries',
              builder: (_, _) => const MyFeedbackScreen(),
              routes: [
                GoRoute(
                  path: ':feedbackId',
                  builder: (_, state) => FeedbackDetailScreen(
                    feedbackId: state.pathParameters['feedbackId']!,
                  ),
                ),
              ],
            ),
          ],
        ),
        GoRoute(
          path: 'notifications',
          builder: (context, state) => NotificationSettingsScreen(
            onBack: () => _popOrGo(context, '/my/settings'),
          ),
        ),
        GoRoute(
          path: 'privacy-policy',
          builder: (context, state) => LegalDocumentScreen(
            title: '개인정보 처리방침',
            onBack: () => _popOrGo(context, '/my/settings'),
            sections: kDebugMode ? privacyPreviewSections : const [],
            effectiveDateLabel: kDebugMode ? legalPreviewEffectiveDate : null,
          ),
        ),
        GoRoute(
          path: 'terms',
          builder: (context, state) => LegalDocumentScreen(
            title: '이용약관',
            onBack: () => _popOrGo(context, '/my/settings'),
            sections: kDebugMode ? termsPreviewSections : const [],
            effectiveDateLabel: kDebugMode ? legalPreviewEffectiveDate : null,
          ),
        ),
      ],
    ),
    GoRoute(
      path: '/my/tone',
      builder: (context, state) =>
          ToneManagementScreen(onBack: () => _popOrGo(context, '/my')),
    ),
  ],
);

void _popOrGo(BuildContext context, String fallback) {
  if (context.canPop()) {
    context.pop();
  } else {
    context.go(fallback);
  }
}

class ReplyApp extends StatelessWidget {
  const ReplyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'Reply',
      theme: buildReplyTheme(),
      routerConfig: _router,
      debugShowCheckedModeBanner: false,
    );
  }
}
