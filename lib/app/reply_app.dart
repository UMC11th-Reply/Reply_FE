import 'package:flutter/foundation.dart' show kDebugMode;
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:reply/ui/tone/views/tone_management_screen.dart';

import '../data/services/keyboard_service.dart';
import '../ui/core/reply_navigation.dart';
import '../ui/core/reply_theme.dart';
import '../ui/core/reply_tokens.dart';
import '../ui/home/home_screen.dart';
import '../ui/my/my_screen.dart';
import '../ui/onboarding/keyboard_guide_screen.dart';
import '../ui/onboarding/keyboard_switch_screen.dart';
import '../ui/onboarding/login_screen.dart';
import '../ui/onboarding/splash_screen.dart';
import '../ui/settings/account_confirmation.dart';
import '../ui/settings/legal_document_preview.dart';
import '../ui/settings/legal_document_screen.dart';
import '../ui/settings/notification_settings_screen.dart';
import '../ui/settings/settings_screen.dart';
import '../ui/store/views/banned_words_screen.dart';

GoRouter _createRouter(String initialLocation) => GoRouter(
  initialLocation: initialLocation,
  routes: [
    ..._onboardingRoutes,
    ShellRoute(
      builder: (context, state, child) => Scaffold(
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
          builder: (context, state) => HomeScreen(
            onKeyboardGuide: () => context.push('/keyboard-guide'),
          ),
        ),
        GoRoute(
          path: '/my',
          builder: (context, state) => MyScreen(
            onSettings: () => context.push('/my/settings'),
            destinations: {
              MyDestination.blockedWords: () =>
                  context.push('/my/banned-words'),
              MyDestination.logout: () => showAccountConfirmation(
                context,
                AccountAction.logout,
                onConfirmed: () => context.go('/onboarding'),
              ),
              MyDestination.withdrawal: () => showAccountConfirmation(
                context,
                AccountAction.withdrawal,
                onConfirmed: () => context.go('/onboarding'),
              ),
              MyDestination.tone: () => context.push('/my/tone'),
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
        onSkip: () => _popOrGo(context, '/'),
        onEnabled: () => _popOrGo(context, '/'),
      ),
    ),
    GoRoute(
      path: '/my/banned-words',
      builder: (context, state) =>
          BannedWordsScreen(onBack: () => _popOrGo(context, '/my')),
    ),
    GoRoute(
      path: '/my/settings',
      builder: (context, state) => SettingsScreen(
        onBack: () => _popOrGo(context, '/my'),
        onNotifications: () => context.push('/my/settings/notifications'),
        onKeyboardGuide: () => context.push('/my/settings/keyboard-guide'),
        onPrivacyPolicy: () => context.push('/my/settings/privacy-policy'),
        onTerms: () => context.push('/my/settings/terms'),
      ),
      routes: [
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
  ],
);

/// 로그인 상태 저장과 실제 Apple·카카오 로그인은 서버 연동 때 연결한다.
/// 그 전까지는 앱을 켤 때마다 온보딩부터 시작한다.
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
          onSkip: () => context.push('/onboarding/login'),
          onEnabled: () => context.push(_keyboardSwitch),
        ),
        routes: [
          GoRoute(
            path: 'switch',
            builder: (context, state) => KeyboardSwitchScreen(
              onBack: () => _popOrGo(context, '/onboarding/keyboard'),
              onSkip: () => context.push('/onboarding/login?done=1'),
              onDone: () => context.push('/onboarding/login?done=2'),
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
          // 가게 정보 입력(B101)이 완성되면 홈 대신 그 화면으로 보낸다.
          onSignedIn: () => context.go('/'),
        ),
      ),
      GoRoute(
        path: 'welcome-back',
        builder: (context, state) =>
            LoginScreen.returning(onSignedIn: () => context.go('/')),
      ),
    ],
  ),
];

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
Future<String> findStartLocation() async {
  const keyboard = KeyboardService();
  final guide = await keyboard.takeResumeLocation();
  if (guide == null) return '/onboarding';
  if (!await keyboard.isReplyEnabled()) return guide;
  return switch (Uri.parse(guide).path) {
    '/keyboard-guide' => '/',
    '/my/settings/keyboard-guide' => '/my/settings',
    _ => _keyboardSwitch,
  };
}

class ReplyApp extends StatefulWidget {
  const ReplyApp({super.key, this.initialLocation = '/onboarding'});

  final String initialLocation;

  @override
  State<ReplyApp> createState() => _ReplyAppState();
}

class _ReplyAppState extends State<ReplyApp> {
  late final _router = _createRouter(widget.initialLocation);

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
    debugShowCheckedModeBanner: false,
  );
}
