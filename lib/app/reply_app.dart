import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:reply/ui/tone/views/tone_management_screen.dart';

import '../data/repositories/auth_repository.dart';
import '../data/repositories/phrase_repository.dart';
import '../data/services/keyboard_service.dart';
import '../domain/models/feedback.dart';
import '../domain/models/monthly_report.dart';
import '../domain/models/phrase_account.dart';
import '../ui/core/reply_keyboard.dart';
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
import '../ui/history/widgets/reply_history_widgets.dart';
import '../ui/home/home_screen.dart';
import '../ui/my/my_screen.dart';
import '../ui/onboarding/keyboard_guide_screen.dart';
import '../ui/onboarding/keyboard_switch_screen.dart';
import '../ui/onboarding/login_screen.dart';
import '../ui/onboarding/splash_screen.dart';
import '../ui/onboarding/views/onboarding_store_screen.dart';
import '../ui/report/views/monthly_report_screen.dart';
import '../ui/report/widgets/report_arrival_listener.dart';
import '../ui/settings/account_confirmation.dart';
import '../ui/settings/legal_document_preview.dart';
import '../ui/settings/legal_document_screen.dart';
import '../ui/settings/notification_settings_screen.dart';
import '../ui/settings/settings_screen.dart';
import '../ui/store/views/banned_words_screen.dart';
import '../ui/store/views/notice_form_screen.dart';
import '../ui/store/views/notice_list_screen.dart';
import '../ui/store/views/reward_policy_screen.dart';
import '../ui/store/views/store_menu_screen.dart';
import '../ui/store/views/store_profile_screen.dart';
import '../ui/template/view_models/phrase_account_view_model.dart';
import '../ui/template/view_models/phrase_categories_view_model.dart';
import '../ui/template/views/phrase_account_gate.dart';
import '../ui/template/views/phrase_category_form_screen.dart';
import '../ui/template/views/phrase_category_list_screen.dart';
import '../ui/usage/views/ad_reward_dialog.dart';
import '../ui/usage/views/usage_screen.dart';

GoRouter _createRouter(String initialLocation) => GoRouter(
  initialLocation: initialLocation,
  routes: [
    ..._onboardingRoutes,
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
        onBack: () => _popOrGo(context, '/'),
        onOpenHistory: () => context.push('/replies'),
        onKeyboardGuide: () => context.push('/keyboard-guide'),
        onAddNotice: (text) => context.push('/notices/new', extra: text),
      ),
    ),
    GoRoute(
      path: '/notices',
      builder: (context, state) => const NoticeListScreen(),
    ),
    // extra로 월별 리포트의 추천 문구를 받으면 내용을 채운 채 연다.
    GoRoute(
      path: '/notices/new',
      builder: (context, state) => NoticeFormScreen(
        recommended: switch (state.extra) {
          final String text => text,
          _ => '',
        },
      ),
    ),
    GoRoute(
      path: '/notices/:id',
      builder: (context, state) =>
          NoticeFormScreen(noticeId: int.tryParse(state.pathParameters['id']!)),
    ),
    GoRoute(path: '/usage', builder: (context, state) => const UsageScreen()),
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
              child: HomeScreen(
                onReport: open,
                onNoticeEdit: () => context.push('/notices'),
                onNoticeAdd: () => context.push('/notices/new'),
                onInquiry: (id) =>
                    context.push('${CustomerSupportScreen.path}/inquiries/$id'),
                onTicket: () => openAdReward(context),
                onUsage: () => context.push('/usage'),
                onKeyboardSetup: () => context.push('/keyboard-guide'),
              ),
            );
          },
        ),
        GoRoute(
          path: '/my',
          builder: (context, state) => Consumer(
            builder: (context, ref, _) {
              // 조회 중이거나 실패하면 잘못된 건수 대신 비워 둔다.
              final count = ref.watch(replyCountProvider).value;
              final account = ref.watch(phraseAccountProvider).value;
              final managedId = account?.managedId;
              final categories = managedId == null
                  ? null
                  : ref
                        .watch(phraseCategoriesViewModelProvider(managedId))
                        .value;
              return MyScreen(
                historySummary: count == null ? '' : '$count건',
                templateSummary: categories == null
                    ? ''
                    : '${categories.length}개 카테고리',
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
                  MyDestination.logout: () => _confirmLeaving(
                    context,
                    AccountAction.logout,
                    (container) => container
                        .read(phraseAccountProvider.notifier)
                        .signOut(),
                    failure: '로그아웃하지 못했어요. 잠시 후 다시 시도해 주세요',
                  ),
                  MyDestination.withdrawal: () => _confirmLeaving(
                    context,
                    AccountAction.withdrawal,
                    // ponytail: 탈퇴 API가 생기기 전까지는 로그아웃하고 기기의 문구만 지운다.
                    (container) => _withdraw(container, account?.id),
                    failure: '탈퇴를 마치지 못했어요. 잠시 후 다시 시도해 주세요',
                  ),
                  MyDestination.tone: () => context.push('/my/tone'),
                  MyDestination.templates: () => context.push('/my/phrases'),
                },
              );
            },
          ),
        ),
      ],
    ),
    GoRoute(
      path: '/keyboard-guide',
      builder: (context, state) => KeyboardGuideScreen(
        location: state.matchedLocation,
        resumed: state.uri.queryParameters.containsKey('resumed'),
        onBack: () => _popOrGo(context, '/'),
        onEnabled: () => _popOrGo(context, '/'),
      ),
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
      builder: (context, state) => MonthlyReportScreen(
        onBack: () => _popOrGo(context, '/my'),
        onOpenHistory: () => context.push('/replies'),
        onKeyboardGuide: () => context.push('/keyboard-guide'),
      ),
    ),
    GoRoute(
      path: '/my/settings',
      builder: (context, state) => SettingsScreen(
        onBack: () => _popOrGo(context, '/my'),
        onCustomerSupport: () => context.push(CustomerSupportScreen.path),
        onNotifications: () => context.push('/my/settings/notifications'),
        onKeyboardGuide: () => context.push('/my/settings/keyboard-guide'),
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
          path: 'keyboard-guide',
          builder: (context, state) => KeyboardGuideScreen(
            location: state.matchedLocation,
            resumed: state.uri.queryParameters.containsKey('resumed'),
            onBack: () => _popOrGo(context, '/my/settings'),
            onSkip: () => _popOrGo(context, '/my/settings'),
            onEnabled: () => _popOrGo(context, '/my/settings'),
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
    GoRoute(
      path: '/my/phrases',
      builder: (context, state) => PhraseAccountGate(
        builder: (accountId) => PhraseCategoryListScreen(
          accountId: accountId,
          onBack: () => _popOrGo(context, '/my'),
        ),
      ),
    ),
    GoRoute(
      path: '/my/phrases/new',
      builder: (context, state) => PhraseAccountGate(
        builder: (accountId) => PhraseCategoryFormScreen(
          accountId: accountId,
          onClose: () => _popOrGo(context, '/my/phrases'),
        ),
      ),
    ),
    GoRoute(
      path: '/my/phrases/:id',
      builder: (context, state) => PhraseAccountGate(
        builder: (accountId) => PhraseCategoryFormScreen(
          accountId: accountId,
          categoryId: state.pathParameters['id'],
          onClose: () => _popOrGo(context, '/my/phrases'),
        ),
      ),
    ),
  ],
);

final _onboardingRoutes = [
  GoRoute(
    path: '/onboarding',
    builder: (context, state) => SplashScreen(
      onStart: () => context.push('/onboarding/keyboard'),
      onLogin: () => context.push('/onboarding/welcome-back'),
    ),
    routes: [
      GoRoute(
        path: 'keyboard',
        builder: (context, state) => KeyboardGuideScreen(
          location: state.matchedLocation,
          resumed: state.uri.queryParameters.containsKey('resumed'),
          onBack: () => _popOrGo(context, '/onboarding'),
          onSkip: () => context.push('/onboarding/login'),
          onEnabled: () => context.push(_keyboardSwitch),
        ),
        routes: [
          GoRoute(
            path: 'switch',
            builder: (context, state) => KeyboardSwitchScreen(
              onBack: () => _popOrGo(context, '/onboarding/keyboard'),
              onDone: (switched) =>
                  context.push('/onboarding/login?done=${switched ? 2 : 1}'),
            ),
          ),
        ],
      ),
      GoRoute(
        path: 'login',
        builder: (context, state) => LoginScreen(
          completedSteps:
              int.tryParse(state.uri.queryParameters['done'] ?? '') ?? 0,
          onBack: () => _popOrGo(context, '/onboarding'),
          onSignedIn: (isNew) => _openAfterLogin(context, isNew),
        ),
      ),
      GoRoute(
        path: 'welcome-back',
        builder: (context, state) => LoginScreen.returning(
          onSignedIn: (isNew) => _openAfterLogin(context, isNew),
        ),
      ),
    ],
  ),
];

void _openAfterLogin(BuildContext context, bool isNewMember) =>
    context.go(isNewMember ? '/onboarding/store' : '/');

/// 만료된 계정도 지울 수 있게 관리할 수 있는 계정이 아니라 보여 주는 계정을 지운다.
/// 확인 팝업을 열 때 계정을 읽지 못한 상태였으면 [accountId]가 없으므로 다시 읽는다.
/// 로그인했지만 회원을 모르면 먼저 확인하고, 확인하지 못하면 탈퇴하지 않는다.
Future<void> _withdraw(ProviderContainer container, String? accountId) async {
  final account = container.read(phraseAccountProvider.notifier);
  var id =
      accountId ??
      (await container.read(phraseRepositoryProvider).fetchAccount()).id;
  if (id == null &&
      (container.read(phraseAccountProvider).value?.isUnknown ?? false)) {
    // 기다리는 동안 다른 회원이 로그인했으면 그 회원을 탈퇴시키지 않는다.
    id = await account.identify();
    if (id == null) throw StateError('탈퇴할 회원을 확인하지 못했습니다.');
  }
  await (id == null ? account.signOut() : account.withdraw(id));
}

/// 확인을 받아 로그아웃이나 탈퇴를 하고 온보딩으로 간다. 실패하면 알리고 화면에 머물러,
/// 다시 시도할 수 있게 한다.
void _confirmLeaving(
  BuildContext context,
  AccountAction action,
  Future<void> Function(ProviderContainer container) leave, {
  required String failure,
}) {
  final container = ProviderScope.containerOf(context, listen: false);
  // 로그아웃하는 중에는 탈퇴할 계정을 알 수 없으므로 끝날 때까지 받지 않는다.
  if (container.read(phraseAccountProvider.notifier).isBusy) return;
  // 기다리는 동안 홈 탭으로 옮겨도 결과를 처리한다.
  final router = GoRouter.of(context);
  showAccountConfirmation(
    context,
    action,
    onConfirmed: () async {
      try {
        await leave(container);
      } catch (_) {
        final current = router.routerDelegate.navigatorKey.currentContext;
        if (current != null && current.mounted) {
          showReplyToast(current, failure);
        }
        return;
      }
      // 이미 온보딩으로 갔거나 다른 계정으로 로그인했으면 옮기지 않는다.
      final location = router.routerDelegate.currentConfiguration.uri.path;
      if (!location.startsWith('/onboarding') &&
          container.read(phraseAccountProvider).value ==
              const PhraseAccount.signedOut()) {
        router.go('/onboarding');
      }
    },
  );
}

void _popOrGo(BuildContext context, String fallback) {
  if (context.canPop()) {
    context.pop();
  } else {
    context.go(fallback);
  }
}

const _keyboardSwitch = '/onboarding/keyboard/switch';

/// 앱을 켤 때 처음 보여 줄 화면.
///
/// 키보드를 설정하는 동안 iOS가 앱을 종료했으면 하던 곳에서 이어간다.
Future<String> findStartLocation({bool signedIn = false}) async {
  const keyboard = KeyboardService();
  final guide = await keyboard.takeResumeLocation();
  if (guide == null) return signedIn ? '/' : '/onboarding';
  // 로그인하지 않았으면 홈이나 설정으로 이어가지 않는다.
  if (!signedIn && !guide.startsWith('/onboarding')) return '/onboarding';
  if (!await keyboard.isReplyEnabled()) return guide;
  return switch (Uri.parse(guide).path) {
    '/keyboard-guide' => '/',
    '/my/settings/keyboard-guide' => '/my/settings',
    _ => _keyboardSwitch,
  };
}

class ReplyApp extends ConsumerStatefulWidget {
  const ReplyApp({super.key, this.initialLocation = '/onboarding'});

  final String initialLocation;

  @override
  ConsumerState<ReplyApp> createState() => _ReplyAppState();
}

class _ReplyAppState extends ConsumerState<ReplyApp> {
  late final _router = _createRouter(widget.initialLocation);

  @override
  void initState() {
    super.initState();
    ref.read(authRepositoryProvider).onExpired = () {
      // 저장하지 못해도 다음에 앱을 켤 때 다시 처리한다.
      ref.read(phraseAccountProvider.notifier).expire().ignore();
      _router.go('/onboarding');
    };
  }

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp.router(
    title: 'Reply',
    theme: buildReplyTheme(),
    routerConfig: _router,
    builder: (_, child) => DismissKeyboardOnTap(child: child!),
    debugShowCheckedModeBanner: false,
  );
}
