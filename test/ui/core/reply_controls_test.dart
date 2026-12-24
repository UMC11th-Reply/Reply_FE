import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reply/ui/core/reply_buttons.dart';
import 'package:reply/ui/core/reply_icon.dart';
import 'package:reply/ui/core/reply_inputs.dart';

import 'package:reply/ui/core/reply_tokens.dart';

import 'widget_support.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadFont);
  for (final (button, height, normal, pressed, disabled) in [
    (
      const ReplyButton.primary(label: '기본', onPressed: noop, showArrow: true),
      52,
      ReplyColors.black,
      ReplyColors.gray800,
      ReplyColors.gray100,
    ),
    (
      const ReplyButton.purple(label: '보라', onPressed: noop),
      56,
      ReplyColors.main500,
      ReplyColors.main700,
      ReplyColors.gray200,
    ),
    (
      const ReplyButton.pill(label: '밝음', onPressed: noop),
      37,
      ReplyColors.white,
      ReplyColors.gray100,
      ReplyColors.gray100,
    ),
    (
      const ReplyButton.pill(
        label: '어두움',
        type: ReplyPillType.dark,
        onPressed: noop,
      ),
      37,
      ReplyColors.black,
      ReplyColors.gray800,
      ReplyColors.gray100,
    ),
    (
      const ReplyButton.pill(
        label: '회색',
        type: ReplyPillType.gray,
        onPressed: noop,
      ),
      37,
      ReplyColors.gray100,
      ReplyColors.gray200,
      ReplyColors.gray100,
    ),
    (
      const ReplyButton.text(label: '문자', onPressed: noop),
      40,
      ReplyColors.gray600,
      ReplyColors.gray900,
      ReplyColors.gray200,
    ),
    (
      const ReplyButton.link(label: '링크', onPressed: noop),
      21,
      ReplyColors.gray600,
      ReplyColors.gray900,
      ReplyColors.gray200,
    ),
  ]) {
    testWidgets('${button.label} 버튼 높이와 기본·눌림·비활성 색상', (tester) async {
      await mount(tester, Center(child: button));
      final finder = find.byType(TextButton);
      final surface = find
          .descendant(of: finder, matching: find.byType(Material))
          .first;
      expect(tester.getSize(surface).height, height);
      final style = tester.widget<TextButton>(finder).style!;
      final color = height == 40 || height == 21
          ? style.foregroundColor!
          : style.backgroundColor!;
      expect(color.resolve({}), normal);
      expect(color.resolve({WidgetState.pressed}), pressed);
      expect(color.resolve({WidgetState.disabled}), disabled);
      expect(
        find.byType(ReplyIcon),
        button.showArrow ? findsOneWidget : findsNothing,
      );
    });
  }

  testWidgets('보라색 버튼을 누르는 동안 그림자가 사라지고 비활성 시 실행되지 않는다', (tester) async {
    var count = 0;
    final shadow = find.byWidgetPredicate(
      (w) =>
          w is DecoratedBox &&
          w.decoration is BoxDecoration &&
          (w.decoration as BoxDecoration).boxShadow ==
              ReplyShadows.primaryButton,
    );
    await mount(
      tester,
      ReplyButton.purple(label: '시작', onPressed: () => count++),
    );
    expect(shadow, findsOneWidget);
    final gesture = await tester.startGesture(
      tester.getCenter(find.text('시작')),
    );
    await tester.pump(const Duration(milliseconds: 150));
    await tester.pump();
    expect(shadow, findsNothing);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(count, 1);
    await mount(tester, const ReplyButton.purple(label: '시작', onPressed: null));
    expect(shadow, findsNothing);
    await tester.tap(find.text('시작'));
    expect(count, 1);
  });

  testWidgets('Simple 버튼과 Chip 선택/해제/비활성', (tester) async {
    bool? result;
    await mount(
      tester,
      const ReplyButton.simple(label: '건너뛰기', onPressed: noop),
    );
    expect(tester.getSize(find.byType(TextButton)).height, 39);
    for (final selected in [false, true]) {
      await mount(
        tester,
        ReplySelectChip(
          label: '선택',
          selected: selected,
          onSelected: (v) => result = v,
        ),
      );
      expect(tester.getSize(find.byType(TextButton)).height, 41);
      await tester.tap(find.text('선택'));
      expect(result, !selected);
    }
    await mount(
      tester,
      const ReplySelectChip(label: '선택', selected: false, onSelected: null),
    );
    expect(
      tester.widget<TextButton>(find.byType(TextButton)).onPressed,
      isNull,
    );
  });

  testWidgets('입력 상태에 따라 힌트, 카운터, 테두리 높이가 바뀐다', (tester) async {
    final c = TextEditingController();
    addTearDown(c.dispose);
    final input = find.byType(TextField);
    double height() => tester.getSize(find.byType(ReplyInputField)).height;
    await mount(
      tester,
      ReplyInputField(controller: c, placeholder: '입력', maxLength: 3),
    );
    expect(height(), 80);
    expect(find.text('0/3'), findsOneWidget);
    await tester.tap(input);
    await tester.pumpAndSettle();
    expect(height(), 81);
    expect(find.text('입력'), findsNothing);
    await tester.enterText(input, '한👩‍💻글자');
    await tester.pump();
    expect(c.text, '한👩‍💻글');
    expect(find.text('3/3'), findsOneWidget);
    FocusManager.instance.primaryFocus!.unfocus();
    await tester.pumpAndSettle();
    expect(height(), 80);
    await mount(
      tester,
      ReplyInputField(controller: c, placeholder: '입력', showCounter: false),
    );
    expect(height(), 54);
    expect(find.text('3/3'), findsNothing);
  });

  for (final search in [false, true]) {
    final label = search ? '검색' : '확인';
    testWidgets('$label 버튼은 포커스 시 표시되고 입력 후 활성화된다', (tester) async {
      final c = TextEditingController();
      addTearDown(c.dispose);
      final values = <String>[];
      await mount(
        tester,
        search
            ? ReplyInputField.search(
                controller: c,
                placeholder: '찾기',
                onSearch: values.add,
              )
            : ReplyInputField.add(
                controller: c,
                placeholder: '추가',
                maxLength: 20,
                onConfirm: values.add,
              ),
      );
      expect(find.text(label), findsNothing);
      expect(
        tester.getSize(find.byType(ReplyInputField)).height,
        search ? 44 : 52,
      );
      await tester.tap(find.byType(TextField));
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextButton>(find.byType(TextButton)).onPressed,
        isNull,
      );
      expect(tester.getSize(find.byType(TextButton)).width, search ? 60 : 64);
      await tester.enterText(find.byType(TextField), '합성');
      await tester.pump();
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      expect(values, ['합성']);
      await tester.testTextInput.receiveAction(
        search ? TextInputAction.search : TextInputAction.done,
      );
      await tester.pumpAndSettle();
      expect(values, ['합성', '합성']);
      expect(find.text(label), findsNothing);
      expect(c.text, '합성');
    });
  }

  testWidgets('문구 조회, 추가, 수정 동작을 외부로 전달한다', (tester) async {
    final c = TextEditingController();
    addTearDown(c.dispose);
    final calls = <String>[];
    await mount(
      tester,
      ReplyPhraseRow.display(text: '문구', onEdit: () => calls.add('수정')),
    );
    await tester.tap(find.text('수정'));
    await mount(
      tester,
      ReplyPhraseRow.create(
        controller: c,
        placeholder: '입력',
        maxLength: 100,
        onCancel: () => calls.add('취소'),
        onAdd: calls.add,
      ),
    );
    expect(tester.getSize(find.byType(ReplyPhraseRow)).height, 151);
    await tester.tap(find.text('추가'));
    await tester.tap(find.text('취소'));
    await tester.enterText(find.byType(TextField), '신규');
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(ReplyPhraseRow)).height, 152);
    await tester.tap(find.text('추가'));
    await mount(
      tester,
      ReplyPhraseRow.edit(
        controller: c,
        placeholder: '입력',
        maxLength: 100,
        onDelete: () => calls.add('삭제'),
        onSave: calls.add,
      ),
    );
    await tester.enterText(find.byType(TextField), '변경');
    await tester.pump();
    await tester.tap(find.text('저장'));
    await tester.tap(find.text('삭제'));
    expect(calls, ['수정', '취소', '신규', '변경', '삭제']);
  });
}
