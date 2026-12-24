import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reply/dev/design_system_screen.dart' as demo;
import 'package:reply/ui/core/reply_buttons.dart';
import 'package:reply/ui/core/reply_feedback.dart';
import 'package:reply/ui/core/reply_rows.dart';

import 'ui/core/widget_support.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadFont);

  testWidgets('개발 진입점에서 입력·선택과 다이얼로그 확인 후 토스트를 조작한다', (tester) async {
    demo.main();
    await tester.pumpAndSettle();
    expect(find.byType(demo.DesignSystemScreen), findsOneWidget);
    expect(find.text('Color  ·  18'), findsOneWidget);
    expect(find.text('Typography  ·  22'), findsOneWidget);

    Future<void> tap(Finder target) async {
      await tester.ensureVisible(target);
      await tester.pumpAndSettle();
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    await tap(find.text('기본'));
    expect(
      tester
          .widget<ReplySelectChip>(find.byType(ReplySelectChip).first)
          .selected,
      isTrue,
    );
    await tap(find.text('Typing').first);
    expect(tester.testTextInput.isVisible, isTrue);
    expect(find.text('테스트 문구'), findsOneWidget);
    await tap(find.text('다이얼로그 열기'));
    expect(find.byType(ReplyDialog), findsOneWidget);
    await tap(
      find.descendant(of: find.byType(ReplyDialog), matching: find.text('확인')),
    );
    expect(find.byType(ReplyDialog), findsNothing);
    expect(find.text('확인했어요'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    expect(find.byType(ReplyToast), findsNothing);
  });

  testWidgets('320 너비, 2배 글자에서 데이터 섹션까지 이동하고 긴 값으로 전환한다', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    demo.main();
    await tester.pumpAndSettle();
    final menu = find.text('데이터');
    await tester.drag(find.byType(ListView), const Offset(-1000, 0));
    await tester.pumpAndSettle();
    await tester.tap(menu);
    await tester.pumpAndSettle();
    expect(find.text('Rows').hitTestable(), findsOneWidget);
    await tester.tap(find.byType(Switch).hitTestable().first);
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<ReplyMenuReactionRow>(find.byType(ReplyMenuReactionRow))
          .good,
      '123,456,789,012,345',
    );
    expect(tester.takeException(), isNull);
  });
}
