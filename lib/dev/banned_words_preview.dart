import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:reply/data/repositories/banned_words_repository.dart';
import 'package:reply/main.dart' as app;
import 'package:reply/ui/core/reply_keyboard.dart';
import 'package:reply/ui/core/reply_theme.dart';
import 'package:reply/ui/store/views/banned_words_screen.dart';

void main() {
  if (!kDebugMode) {
    app.main();
    return;
  }

  // 시뮬레이터에서 50개 제한을 바로 확인할 때만 사용한다.
  final repository = BannedWordsRepository();
  if (const bool.fromEnvironment('PREVIEW_BANNED_WORD_LIMIT')) {
    repository.save(const [
      '무조건',
      '100% 환불',
      '공짜',
      '평생 무료',
      '전액 환불',
      '보상해 드릴게요',
      '무료 서비스',
      '쿠폰 드려요',
      '다음엔 공짜',
      '사은품 증정',
      '무한 리필',
      '최저가',
      '절대',
      '100% 만족',
      '책임질게요',
      '배달비 환불',
      '현금 보상',
      '위로금',
      '공짜 음료',
      '서비스 추가',
      '리뷰 이벤트',
      '별점 5점',
      '리뷰 삭제',
      '블랙컨슈머',
      '진상',
      '거짓말',
      '고소',
      '신고할게요',
      '보험 처리',
      '재조리 무료',
      '무료 배달',
      '포인트 지급',
      '적립금',
      '할인 쿠폰',
      '반값',
      '덤',
      '보장',
      '약속드려요',
      '확실히',
      '완벽하게',
      '최고의 맛',
      '유일한',
      '전국 1등',
      '원조',
      '무첨가',
      '100% 국내산',
      '유기농',
      '무설탕',
      '평생 할인',
    ]);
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
      overrides: [bannedWordsRepositoryProvider.overrideWithValue(repository)],
      child: MaterialApp.router(
        builder: (context, child) => DismissKeyboardOnTap(child: child!),
        debugShowCheckedModeBanner: false,
        theme: buildReplyTheme(),
        routerConfig: router,
      ),
    ),
  );
}
