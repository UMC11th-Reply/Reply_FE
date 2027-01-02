import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reply/app/reply_app.dart';
import 'package:reply/ui/core/reply_buttons.dart';

import '../../mock_repositories.dart';
import 'widget_support.dart';

const _height = 844.0;

/// 입력칸이 있는 모든 화면과, 입력칸 밖에서 누를 글자.
const _inputScreens = {
  '/onboarding/keyboard/switch': '키보드 교체',
  '/onboarding/store': '가게 이름',
  '/my/store-profile': '가게 이름',
  '/my/store-menus': '등록한 메뉴 및 서비스',
  '/my/reward-policy': '가게 연락처',
  '/my/banned-words': '금지어 설정',
  '/notices/new': '공지 내용',
  '/replies': '답글 히스토리',
  '/my/settings/support/new/inquiry': '문의하기',
  '/my/settings/support/new/bug': '버그 신고',
  '/my/settings/support/new/suggestion': '기능 제안',
  '/my/settings/support/new/awkward': '답글이 어색해요',
  '/my/settings/support/new/praise': '칭찬하기',
};

/// 하단 버튼이 키보드를 따라 움직이는 화면.
const _buttonScreens = {
  '/onboarding/store': '저장하고 시작하기',
  '/my/store-profile': '저장',
  '/my/store-menus': '저장',
  '/my/reward-policy': '저장',
  '/notices/new': '등록하기',
};

Future<void> _open(
  WidgetTester tester,
  String path, {
  double safeBottom = 34,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(390, _height);
  tester.view.viewPadding = FakeViewPadding(top: 47, bottom: safeBottom);
  tester.view.padding = FakeViewPadding(top: 47, bottom: safeBottom);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: mockStoreData(),
      child: ReplyApp(initialLocation: path),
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

Future<void> _focus(WidgetTester tester, Finder field) async {
  await tester.ensureVisible(field);
  await tester.tap(field);
  await tester.pumpAndSettle();
  expect(tester.testTextInput.isVisible, isTrue);
}

void main() {
  setUpAll(loadFont);

  for (final MapEntry(key: path, value: outside) in _inputScreens.entries) {
    testWidgets('$path: 입력칸 밖을 누르면 키보드가 내려간다', (tester) async {
      await _open(tester, path);
      final field = find.byType(TextField).last;
      await _focus(tester, field);

      // 입력칸을 다시 눌러도 닫히지 않는다.
      await tester.tap(field);
      await tester.pumpAndSettle();
      expect(tester.testTextInput.isVisible, isTrue);

      await tester.tap(find.text(outside).last);
      await tester.pumpAndSettle();
      expect(tester.testTextInput.isVisible, isFalse);
    });
  }

  for (final MapEntry(key: path, value: button) in _buttonScreens.entries) {
    for (final safeBottom in [34.0, 0.0]) {
      testWidgets('$path: 키보드가 내려가는 동안 버튼이 튀지 않는다 (하단 $safeBottom)', (
        tester,
      ) async {
        await _open(tester, path, safeBottom: safeBottom);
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
    await _open(tester, '/my/store-profile');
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
    await _open(tester, '/my/store-profile');
    await tester.enterText(find.byType(TextField), '');
    await tester.pumpAndSettle();
    final button = find.widgetWithText(ReplyButton, '저장');
    expect(tester.widget<ReplyButton>(button).onPressed, isNull);
    expect(tester.testTextInput.isVisible, isTrue);

    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(tester.testTextInput.isVisible, isFalse);
  });

  testWidgets('말투 관리: 적던 답글을 남긴 채 키보드가 내려간다', (tester) async {
    await _open(tester, '/my/tone');
    await tester.scrollUntilVisible(
      find.text('+ 답글 추가'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('+ 답글 추가'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '또 오세요');
    await tester.pumpAndSettle();
    expect(tester.testTextInput.isVisible, isTrue);

    await tester.tap(find.text('직접 추가하기'));
    await tester.pumpAndSettle();
    expect(tester.testTextInput.isVisible, isFalse);
    expect(find.text('또 오세요'), findsOneWidget);

    await tester.tap(find.text('추가'));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNothing);
    expect(find.text('또 오세요'), findsOneWidget);
  });

  testWidgets('화면을 밀어 움직이는 동안에는 키보드가 그대로 있다', (tester) async {
    await _open(tester, '/my/store-profile');
    await _focus(tester, find.byType(TextField));
    await tester.drag(find.text('가게 이름'), const Offset(0, -60));
    await tester.pumpAndSettle();
    expect(tester.testTextInput.isVisible, isTrue);
  });

  testWidgets('시트는 바깥을 누르면 닫히고 안쪽을 누르면 그대로 있다', (tester) async {
    await _open(tester, '/notices/new');
    await _focus(tester, find.byType(TextField));
    await tester.tap(find.text('끝나는 날'));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsOneWidget);

    await tester.tapAt(
      tester.getTopLeft(find.byType(BottomSheet)) + const Offset(40, 24),
    );
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsOneWidget);

    await tester.tapAt(const Offset(195, 20));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
  });

  testWidgets('팝업은 버튼과 바깥 누르기가 그대로 동작한다', (tester) async {
    await _open(tester, '/my/store-profile');
    await tester.enterText(find.byType(TextField), '새 이름');
    await tester.pumpAndSettle();
    final dialog = find.text('저장하지 않고 나갈까요?');

    Future<void> openDialog() async {
      await tester.tap(find.byTooltip('뒤로가기'));
      await tester.pumpAndSettle();
      expect(dialog, findsOneWidget);
    }

    await openDialog();
    await tester.tapAt(const Offset(195, 20));
    await tester.pumpAndSettle();
    expect(dialog, findsNothing);
    expect(find.text('새 이름'), findsOneWidget);

    await openDialog();
    await tester.tap(find.text('계속 수정하기'));
    await tester.pumpAndSettle();
    expect(dialog, findsNothing);
    expect(find.text('새 이름'), findsOneWidget);

    await openDialog();
    await tester.tap(find.text('나가기'));
    await tester.pumpAndSettle();
    expect(find.text('새 이름'), findsNothing);
  });
}
