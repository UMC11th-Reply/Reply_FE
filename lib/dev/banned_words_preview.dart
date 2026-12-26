import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:reply/main.dart' as app;
import 'package:reply/ui/core/reply_theme.dart';
import 'package:reply/ui/store/views/banned_words_screen.dart';

void main() {
  if (!kDebugMode) {
    app.main();
    return;
  }

  final router = GoRouter(
    initialLocation: '/banned-words',
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => Scaffold(
          body: SafeArea(
            child: ListTile(
              title: const Text('금지어 설정'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push('/banned-words'),
            ),
          ),
        ),
        routes: [
          GoRoute(
            path: 'banned-words',
            builder: (context, state) =>
                BannedWordsScreen(onBack: () => context.pop()),
          ),
        ],
      ),
    ],
  );

  runApp(
    ProviderScope(
      child: MaterialApp.router(
        debugShowCheckedModeBanner: false,
        theme: buildReplyTheme(),
        routerConfig: router,
      ),
    ),
  );
}
