import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reply/ui/core/reply_buttons.dart';
import 'package:reply/ui/core/reply_theme.dart';
import 'package:reply/ui/onboarding/views/onboarding_store_screen.dart';
import 'package:reply/ui/store/views/notice_form_screen.dart';
import 'package:reply/ui/store/views/reward_policy_screen.dart';
import 'package:reply/ui/store/views/store_menu_screen.dart';
import 'package:reply/ui/store/views/store_profile_screen.dart';

import '../core/widget_support.dart';

const _height = 844.0;

final _screens = <(Widget, String title, String button)>[
  (OnboardingStoreScreen(onFinished: () {}), '가게 이름', '저장하고 시작하기'),
  (const StoreProfileScreen(), '가게 이름', '저장'),
  (const StoreMenuScreen(), '등록한 메뉴 및 서비스', '저장'),
  (const RewardPolicyScreen(), '보상 정책', '저장'),
  (const NoticeFormScreen(), '공지 내용', '등록하기'),
];

Future<void> _open(
  WidgetTester tester,
  Widget screen, {
  double safeBottom = 34,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(390, _height);
  tester.view.viewPadding = FakeViewPadding(top: 47, bottom: safeBottom);
  tester.view.padding = FakeViewPadding(top: 47, bottom: safeBottom);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      child: MaterialApp(theme: buildReplyTheme(), home: screen),
    ),
  );
  await tester.pumpAndSettle();
}

/// iOS처럼 키보드가 올라온 만큼 홈 표시줄 여백이 줄어든다.
Future<void> _showKeyboard(
  WidgetTester tester,
  double height,
  double safeBottom,
) async {
  tester.view.viewInsets = FakeViewPadding(bottom: height);
  tester.view.padding = FakeViewPadding(
    top: 47,
    bottom: (safeBottom - height).clamp(0, safeBottom),
  );
  await tester.pump();
}

void main() {
  setUpAll(loadFont);

  for (final (screen, title, button) in _screens) {
    final name = screen.runtimeType;

    testWidgets('$name: 입력칸 밖을 누르면 키보드가 내려간다', (tester) async {
      await _open(tester, screen);
      await tester.tap(find.byType(TextField).first);
      await tester.pumpAndSettle();
      expect(tester.testTextInput.isVisible, isTrue);

      // 입력칸을 다시 눌러도 닫히지 않는다.
      await tester.tap(find.byType(TextField).first);
      await tester.pumpAndSettle();
      expect(tester.testTextInput.isVisible, isTrue);

      await tester.tap(find.text(title).last);
      await tester.pumpAndSettle();
      expect(tester.testTextInput.isVisible, isFalse);
    });

    for (final safeBottom in [34.0, 0.0]) {
      testWidgets('$name: 키보드가 내려가는 동안 버튼이 튀지 않는다 (하단 $safeBottom)', (
        tester,
      ) async {
        await _open(tester, screen, safeBottom: safeBottom);
        final finder = find.widgetWithText(ReplyButton, button);
        final closed = tester.getRect(finder).bottom;
        await _showKeyboard(tester, 300, safeBottom);
        var previous = tester.getRect(finder).bottom;
        expect(previous, lessThan(_height - 300));
        for (var height = 299.0; height >= 0; height--) {
          await _showKeyboard(tester, height, safeBottom);
          final bottom = tester.getRect(finder).bottom;
          // 키보드보다 빨리 움직이거나 되돌아 올라가지 않는다.
          expect(bottom - previous, inInclusiveRange(0, 1), reason: '$height');
          expect(bottom, lessThanOrEqualTo(_height - height));
          previous = bottom;
        }
        expect(previous, closed);
      });
    }
  }

  testWidgets('칩을 누르면 선택만 바뀌고 키보드는 그대로 있다', (tester) async {
    await _open(tester, const StoreProfileScreen());
    await tester.tap(find.byType(TextField));
    await tester.pumpAndSettle();
    final chip = find.widgetWithText(ReplySelectChip, '음식점');
    final selected = tester.widget<ReplySelectChip>(chip).selected;

    await tester.tap(chip);
    await tester.pumpAndSettle();
    expect(tester.widget<ReplySelectChip>(chip).selected, !selected);
    expect(tester.testTextInput.isVisible, isTrue);
  });

  testWidgets('비활성 버튼을 누르면 키보드가 내려간다', (tester) async {
    await _open(tester, const StoreProfileScreen());
    await tester.enterText(find.byType(TextField), '');
    await tester.pumpAndSettle();
    final button = find.widgetWithText(ReplyButton, '저장');
    expect(tester.widget<ReplyButton>(button).onPressed, isNull);
    expect(tester.testTextInput.isVisible, isTrue);

    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(tester.testTextInput.isVisible, isFalse);
  });
}
