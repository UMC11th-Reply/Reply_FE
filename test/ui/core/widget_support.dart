import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reply/ui/core/reply_theme.dart';

Future<void> loadFont() async {
  final loader = FontLoader('Pretendard')
    ..addFont(rootBundle.load('assets/fonts/PretendardVariable.ttf'));
  await loader.load();
}

Future<void> mount(
  WidgetTester tester,
  Widget child, {
  double width = 350,
  double scale = 1,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: buildReplyTheme(),
      home: Scaffold(
        body: MediaQuery.withClampedTextScaling(
          minScaleFactor: scale,
          maxScaleFactor: scale,
          child: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(width: width, child: child),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void noop() {}
