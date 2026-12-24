import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../ui/core/reply_theme.dart';
import '../ui/home/home_screen.dart';
import '../ui/my/my_screen.dart';
import '../ui/settings/notification_settings_screen.dart';
import '../ui/settings/settings_screen.dart';

final _router = GoRouter(
  routes: [
    ShellRoute(
      builder: (context, state, child) => Scaffold(
        body: SafeArea(bottom: false, child: child),
        bottomNavigationBar: NavigationBar(
          selectedIndex: state.uri.path == '/my' ? 1 : 0,
          onDestinationSelected: (index) =>
              context.go(index == 0 ? '/' : '/my'),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.home_outlined), label: '홈'),
            NavigationDestination(
              icon: Icon(Icons.person_outline),
              label: '마이',
            ),
          ],
        ),
      ),
      routes: [
        GoRoute(path: '/', builder: (context, state) => const HomeScreen()),
        GoRoute(
          path: '/my',
          builder: (context, state) =>
              MyScreen(onSettings: () => context.push('/my/settings')),
        ),
      ],
    ),
    GoRoute(
      path: '/my/settings',
      builder: (context, state) => SettingsScreen(
        onBack: () => _popOrGo(context, '/my'),
        onNotifications: () => context.push('/my/settings/notifications'),
      ),
      routes: [
        GoRoute(
          path: 'notifications',
          builder: (context, state) => NotificationSettingsScreen(
            onBack: () => _popOrGo(context, '/my/settings'),
          ),
        ),
      ],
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
