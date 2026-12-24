import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../ui/core/reply_navigation.dart';
import '../ui/core/reply_theme.dart';
import '../ui/core/reply_tokens.dart';
import '../ui/home/home_screen.dart';
import '../ui/my/my_screen.dart';

final _router = GoRouter(
  routes: [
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
        GoRoute(path: '/', builder: (context, state) => const HomeScreen()),
        GoRoute(path: '/my', builder: (context, state) => const MyScreen()),
      ],
    ),
  ],
);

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
