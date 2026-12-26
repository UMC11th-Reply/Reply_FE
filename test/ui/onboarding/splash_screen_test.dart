import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reply/ui/core/reply_theme.dart';
import 'package:reply/ui/onboarding/splash_screen.dart';

import '../core/widget_support.dart';

void main() {
  setUpAll(loadFont);

  Future<List<String>> open(
    WidgetTester tester, {
    Size size = const Size(390, 844),
    bool reduceMotion = false,
    double textScale = 1,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final taps = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: buildReplyTheme(),
        home: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              disableAnimations: reduceMotion,
              textScaler: TextScaler.linear(textScale),
            ),
            child: SplashScreen(
              onStart: () => taps.add('start'),
              onLogin: () => taps.add('login'),
            ),
          ),
        ),
      ),
    );
    return taps;
  }

  testWidgets('답글 작성부터 시작 버튼까지 순서대로 재생한다', (tester) async {
    final taps = await open(tester);
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.text('맛있게 드셔서 감사합니다ㅎ'), findsOneWidget);

    await tester.tap(find.text('시작하기'), warnIfMissed: false);
    expect(taps, isEmpty);

    await tester.pump(const Duration(milliseconds: 700));
    expect(find.text('또 오세요ㅎㅎ'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1600));
    final reply = find.textContaining('바삭하게 또 준비해 둘게요');
    expect(tester.getSize(reply).height, 48, reason: '답글은 두 줄이다');
    await tester.pump(const Duration(milliseconds: 1300));
    expect(find.text('128'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1200));
    expect(find.text('152'), findsOneWidget);

    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    await tester.tap(find.text('시작하기'));
    await tester.tap(find.text('로그인'));
    expect(taps, ['start', 'login']);
  });

  testWidgets('동작 줄이기를 켜면 바로 마지막 화면을 보여준다', (tester) async {
    final taps = await open(tester, reduceMotion: true);
    await tester.tap(find.text('시작하기'));
    expect(taps, ['start']);
  });

  testWidgets('재생 중에 화면을 닫아도 오류가 없다', (tester) async {
    await open(tester);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 7));
    expect(tester.takeException(), isNull);
  });

  testWidgets('작은 화면과 큰 글자에서 문구와 버튼이 겹치지 않는다', (tester) async {
    await open(
      tester,
      size: const Size(320, 568),
      textScale: 2,
      reduceMotion: true,
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(
      tester.getBottomLeft(find.textContaining('리뷰 답글,')).dy,
      lessThan(tester.getTopLeft(find.text('시작하기')).dy),
    );
  });
}
