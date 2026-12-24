import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reply/app/reply_app.dart';
import 'package:reply/ui/my/my_screen.dart';
import 'package:reply/ui/settings/notification_settings_screen.dart';
import 'package:reply/ui/settings/settings_screen.dart';

void main() {
  testWidgets('마이에서 설정과 알림 설정을 열고 설정값을 유지한다', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: ReplyApp()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('마이'));
    await tester.pumpAndSettle();
    expect(find.byType(MyScreen), findsOneWidget);
    await tester.tap(find.byTooltip('설정'));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsOneWidget);
    await tester.tap(find.text('알림 설정'));
    await tester.pumpAndSettle();
    expect(find.byType(NotificationSettingsScreen), findsOneWidget);

    SwitchListTile setting(String label) =>
        tester.widget(find.widgetWithText(SwitchListTile, label));

    expect(setting('서비스 공지').value, isFalse);
    await tester.tap(find.text('서비스 공지'));
    await tester.pumpAndSettle();
    expect(setting('서비스 공지').value, isTrue);

    await tester.tap(find.text('전체 알림'));
    await tester.pumpAndSettle();
    expect(setting('서비스 공지').value, isFalse);
    expect(setting('서비스 공지').onChanged, isNull);
    await tester.tap(find.text('전체 알림'));
    await tester.pumpAndSettle();
    expect(setting('서비스 공지').value, isTrue);

    await tester.tap(find.byTooltip('뒤로가기'));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsOneWidget);
    await tester.tap(find.text('알림 설정'));
    await tester.pumpAndSettle();
    expect(setting('서비스 공지').value, isTrue);
    await tester.tap(find.byTooltip('뒤로가기'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('뒤로가기'));
    await tester.pumpAndSettle();
    expect(find.byType(MyScreen), findsOneWidget);
  });

  testWidgets('작은 마이 화면에서 기능 담당자의 진입 동작을 실행한다', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    final opened = <MyDestination>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MyScreen(
            onSettings: () {},
            historySummary: '8건',
            destinations: {
              MyDestination.report: () => opened.add(MyDestination.report),
              MyDestination.history: () => opened.add(MyDestination.history),
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final report = find.text('월별 리포트');
    final history = find.text('답글 내역');
    await tester.scrollUntilVisible(report, 160);
    await tester.ensureVisible(history);
    await tester.pumpAndSettle();
    expect(find.text('8건'), findsOneWidget);
    await tester.tap(history);
    await tester.ensureVisible(report);
    await tester.pumpAndSettle();
    await tester.tap(report);

    expect(opened, [MyDestination.history, MyDestination.report]);
    expect(tester.takeException(), isNull);
  });
}
