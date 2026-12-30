import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reply/domain/models/phrase_category.dart';
import 'package:reply/ui/core/reply_buttons.dart';
import 'package:reply/ui/core/reply_feedback.dart';
import 'package:reply/ui/core/reply_inputs.dart';
import 'package:reply/ui/template/views/phrase_category_form_screen.dart';
import 'package:reply/ui/template/views/phrase_category_list_screen.dart';

import '../core/widget_support.dart';
import 'phrase_test_support.dart';

final _list = find.byType(PhraseCategoryListScreen);
final _form = find.byType(PhraseCategoryFormScreen);
final _handles = find.bySemanticsLabel('순서 바꾸기');
final _nameField = find.byType(TextField).first;
final _phraseField = find.byType(TextField).last;
final _saveButton = find.widgetWithText(ReplyButton, '저장');

FakePhraseRepository _repository(List<String> phrases) =>
    FakePhraseRepository([categoryWith(phrases), ...categoriesOf(3).skip(1)]);

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await settle(tester);
}

Future<void> _openForm(
  WidgetTester tester,
  FakePhraseRepository repository, {
  Size size = const Size(390, 844),
  double textScale = 1,
}) async {
  await openApp(tester, repository, size: size, textScale: textScale);
  await _tap(tester, find.text(repository.categories.first.name));
}

/// 목록이 길면 맨 아래의 [문구 추가]가 보일 때까지 민다.
Future<void> _revealAddRow(WidgetTester tester) async {
  final row = find.text('문구 추가');
  await tester.scrollUntilVisible(
    row,
    100,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.ensureVisible(row);
  await tester.pumpAndSettle();
}

Future<void> _drag(WidgetTester tester, Finder handle, double dy) async {
  final gesture = await tester.startGesture(tester.getCenter(handle));
  await tester.pump(const Duration(milliseconds: 50));
  for (var i = 0; i < 10; i++) {
    await gesture.moveBy(Offset(0, dy / 10));
    await tester.pump(const Duration(milliseconds: 50));
  }
  await tester.pump(const Duration(milliseconds: 300));
  await gesture.up();
  await settle(tester);
}

/// 위에서 아래로 놓인 순서대로 글을 읽는다.
List<String> _orderOf(WidgetTester tester, List<String> texts) =>
    [...texts]..sort(
      (a, b) => tester
          .getTopLeft(find.text(a))
          .dy
          .compareTo(tester.getTopLeft(find.text(b)).dy),
    );

bool _isEnabled(WidgetTester tester, Finder button) =>
    tester.widget<ReplyButton>(button).onPressed != null;

void main() {
  setUpAll(loadFont);

  group('기본 문구 관리', () {
    testWidgets('마이에서 들어가고 개수가 함께 바뀐다', (tester) async {
      final repository = _repository(['하나', '둘']);
      await openApp(tester, repository, location: '/my');
      expect(find.text('3개 카테고리'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('기본 문구 관리'),
        100,
        scrollable: find.byType(Scrollable).first,
      );
      await _tap(tester, find.text('기본 문구 관리'));
      expect(_list, findsOneWidget);
      expect(find.text('2개'), findsOneWidget);
      expect(find.text('0개'), findsNWidgets(2));

      await _tap(tester, find.byTooltip('카테고리 추가'));
      await tester.enterText(_nameField, '배달 지연');
      await tester.pump();
      await _tap(tester, _saveButton);
      expect(_list, findsOneWidget);
      expect(find.text('배달 지연'), findsOneWidget);
      expect(repository.categories, hasLength(4));

      await _tap(tester, find.byTooltip('뒤로가기'));
      expect(_list, findsNothing);
      expect(find.text('4개 카테고리'), findsOneWidget);
    });

    testWidgets('저장된 문구를 불러오지 못하면 마이에서 개수를 비워 둔다', (tester) async {
      final repository = FakePhraseRepository()..failsToFetch = true;
      await openApp(tester, repository, location: '/my');
      expect(find.textContaining('개 카테고리'), findsNothing);
    });

    testWidgets('불러오지 못하면 다시 시도할 수 있다', (tester) async {
      final repository = FakePhraseRepository()..failsToFetch = true;
      await openApp(tester, repository);
      expect(find.text('기본 문구를 불러오지 못했어요'), findsOneWidget);
      expect(find.byTooltip('카테고리 추가'), findsNothing);
      repository.failsToFetch = false;
      await _tap(tester, find.text('다시 시도'));
      expect(find.text('재주문 감사'), findsOneWidget);
    });

    testWidgets('8개면 추가 화면 대신 토스트를 보여 준다', (tester) async {
      await openApp(tester, FakePhraseRepository(categoriesOf(8)));
      await tester.tap(find.byTooltip('카테고리 추가'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(_form, findsNothing);
      expect(find.text('카테고리는 8개까지 만들 수 있어요'), findsOneWidget);
      // 피그마의 토스트 위치 (53:34034).
      final toast = tester.getRect(
        find.descendant(
          of: find.byType(ReplyToast),
          matching: find.byType(DecoratedBox),
        ),
      );
      expect(toast.top, 749);
      expect(toast.bottom, 786);
      await tester.pumpAndSettle(const Duration(seconds: 1));
    });

    testWidgets('손잡이로 순서를 바꾸고 저장한다', (tester) async {
      final repository = FakePhraseRepository(categoriesOf(4));
      const names = ['분류1', '분류2', '분류3', '분류4'];
      await openApp(tester, repository);
      await _drag(tester, _handles.first, 120);
      expect(_orderOf(tester, names), ['분류2', '분류3', '분류1', '분류4']);
      await _drag(tester, _handles.last, -200);
      expect(_orderOf(tester, names), ['분류4', '분류2', '분류3', '분류1']);
      expect(repository.categories.map((item) => item.id), [
        'c4',
        'c2',
        'c3',
        'c1',
      ]);
    });

    testWidgets('손잡이가 아닌 곳을 밀면 순서가 바뀌지 않는다', (tester) async {
      final repository = FakePhraseRepository(categoriesOf(8));
      await openApp(tester, repository, size: const Size(320, 480));
      final before = tester.getTopLeft(find.text('분류5')).dy;
      await tester.drag(find.text('분류3'), const Offset(0, -150));
      await settle(tester);
      expect(repository.saveCount, 0);
      expect(_list, findsOneWidget);
      expect(tester.getTopLeft(find.text('분류5')).dy, lessThan(before));
    });

    testWidgets('순서를 저장하지 못하면 되돌리고 알린다', (tester) async {
      final repository = FakePhraseRepository(categoriesOf(3))
        ..failsToSave = true;
      await openApp(tester, repository);
      final gesture = await tester.startGesture(
        tester.getCenter(_handles.first),
      );
      await tester.pump(const Duration(milliseconds: 50));
      await gesture.moveBy(const Offset(0, 30));
      await tester.pump(const Duration(milliseconds: 50));
      await gesture.moveBy(const Offset(0, 60));
      await tester.pump(const Duration(milliseconds: 400));
      await gesture.up();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('바꾸지 못했어요. 잠시 후 다시 시도해 주세요'), findsOneWidget);
      expect(_orderOf(tester, ['분류1', '분류2', '분류3']), ['분류1', '분류2', '분류3']);
      await tester.pumpAndSettle(const Duration(seconds: 1));
    });
  });

  group('카테고리 추가', () {
    testWidgets('이름에 포커스를 두고, 이름이 있어야 저장할 수 있다', (tester) async {
      final repository = _repository([]);
      await openApp(tester, repository);
      await _tap(tester, find.byTooltip('카테고리 추가'));
      expect(find.text('카테고리 추가'), findsOneWidget);
      expect(find.text('삭제'), findsNothing);
      expect(tester.widget<TextField>(_nameField).focusNode!.hasFocus, isTrue);
      expect(find.text('0/10'), findsOneWidget);
      expect(find.text('문구 0/10'), findsOneWidget);
      expect(_isEnabled(tester, _saveButton), isFalse);
      await tester.enterText(_nameField, '   ');
      await tester.pump();
      expect(_isEnabled(tester, _saveButton), isFalse);
      await tester.enterText(_nameField, '가나다라마바사아자차카타');
      await tester.pump();
      expect(find.text('10/10'), findsOneWidget);
      expect(find.text('가나다라마바사아자차'), findsOneWidget);
      expect(_isEnabled(tester, _saveButton), isTrue);
    });

    testWidgets('저장하기 전에 문구를 넣고 한 번에 저장한다', (tester) async {
      final repository = _repository([]);
      await openApp(tester, repository);
      await _tap(tester, find.byTooltip('카테고리 추가'));
      await tester.enterText(_nameField, '새 분류');
      await _tap(tester, find.text('문구 추가'));
      await tester.enterText(_phraseField, '첫 문구');
      await tester.pump();
      await _tap(tester, find.text('추가'));
      expect(find.text('문구 1/10'), findsOneWidget);
      expect(repository.saveCount, 0);
      await _tap(tester, _saveButton);
      expect(_list, findsOneWidget);
      expect(repository.categories.last.name, '새 분류');
      expect(repository.categories.last.phrases.single.text, '첫 문구');
    });

    testWidgets('저장을 두 번 눌러도 한 번만 저장한다', (tester) async {
      final repository = _repository([]);
      final gate = Completer<void>();
      repository.saveGate = gate.future;
      await openApp(tester, repository);
      await _tap(tester, find.byTooltip('카테고리 추가'));
      await tester.enterText(_nameField, '새 분류');
      await tester.pump();
      final position = tester.getCenter(_saveButton);
      await tester.tapAt(position);
      await tester.tapAt(position);
      await tester.pump();
      await tester.tapAt(position);
      gate.complete();
      await settle(tester);
      expect(repository.saveCount, 1);
      expect(_list, findsOneWidget);
    });
  });

  group('카테고리 수정', () {
    testWidgets('저장한 이름과 문구를 보여 주고 바꾼 내용을 저장한다', (tester) async {
      final repository = _repository(['하나', '둘']);
      await _openForm(tester, repository);
      expect(find.text('카테고리 수정'), findsOneWidget);
      expect(find.text('칭찬'), findsOneWidget);
      expect(find.text('2/10'), findsOneWidget);
      expect(find.text('문구 2/10'), findsOneWidget);
      await tester.enterText(_nameField, '감사');
      await tester.pump();
      await _tap(tester, _saveButton);
      expect(find.text('감사'), findsOneWidget);
      expect(repository.categories.first.name, '감사');
    });

    testWidgets('저장에 실패하면 화면을 닫지 않고 알린다', (tester) async {
      final repository = _repository(['하나'])..failsToSave = true;
      await _openForm(tester, repository);
      await tester.enterText(_nameField, '감사');
      await tester.pump();
      await _tap(tester, _saveButton);
      expect(_form, findsOneWidget);
      expect(find.text('저장하지 못했어요. 잠시 후 다시 시도해 주세요'), findsOneWidget);
      expect(find.text('감사'), findsOneWidget);
      repository.failsToSave = false;
      await _tap(tester, _saveButton);
      expect(_form, findsNothing);
    });

    testWidgets('바꾸지 않았으면 바로 나가고, 바꿨으면 확인한 뒤 버린다', (tester) async {
      final repository = _repository(['하나']);
      await _openForm(tester, repository);
      await _tap(tester, find.byTooltip('뒤로가기'));
      expect(_form, findsNothing);

      await _tap(tester, find.text('칭찬'));
      await tester.enterText(_nameField, '감사');
      await tester.pump();
      await _tap(tester, find.byTooltip('뒤로가기'));
      expect(find.text('저장하지 않고 나갈까요?'), findsOneWidget);
      await _tap(tester, find.text('계속 수정하기'));
      expect(find.text('감사'), findsOneWidget);
      // 밀어서 뒤로 가도 같은 확인을 거친다.
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await _tap(tester, find.text('나가기'));
      expect(_list, findsOneWidget);
      expect(find.text('칭찬'), findsOneWidget);
      expect(repository.saveCount, 0);
    });

    testWidgets('적다 만 문구가 있으면 나가기 전에 확인한다', (tester) async {
      await _openForm(tester, _repository(['하나']));
      await _tap(tester, find.text('문구 추가'));
      await tester.enterText(_phraseField, '적던 문구');
      await tester.pump();
      await _tap(tester, find.byTooltip('뒤로가기'));
      expect(find.text('저장하지 않고 나갈까요?'), findsOneWidget);
      await _tap(tester, find.text('계속 수정하기'));
      expect(find.text('적던 문구'), findsOneWidget);
    });

    testWidgets('문구 순서를 바꾸고 저장한다', (tester) async {
      final repository = _repository(['하나', '둘', '셋']);
      await _openForm(tester, repository);
      await _drag(tester, _handles.first, 110);
      expect(_orderOf(tester, ['하나', '둘', '셋']), ['둘', '셋', '하나']);
      expect(repository.saveCount, 0);
      await _tap(tester, _saveButton);
      expect(repository.categories.first.phrases.map((item) => item.id), [
        'p2',
        'p3',
        'p1',
      ]);
    });
  });

  group('문구 추가와 수정', () {
    testWidgets('목록 아래에서 적어 넣고 입력칸을 닫는다', (tester) async {
      await _openForm(tester, _repository(['하나']));
      await _tap(tester, find.text('문구 추가'));
      expect(find.byType(TextField), findsNWidgets(2));
      expect(
        tester.widget<TextField>(_phraseField).focusNode!.hasFocus,
        isTrue,
      );
      expect(find.text('0/100'), findsOneWidget);
      expect(_isEnabled(tester, find.widgetWithText(ReplyButton, '추가')), false);
      await tester.enterText(_phraseField, '  \n ');
      await tester.pump();
      expect(_isEnabled(tester, find.widgetWithText(ReplyButton, '추가')), false);
      await tester.enterText(_phraseField, '가' * 120);
      await tester.pump();
      expect(find.text('100/100'), findsOneWidget);
      await tester.enterText(_phraseField, '둘');
      await tester.pump();
      await _tap(tester, find.text('추가'));
      expect(find.byType(TextField), findsOneWidget);
      expect(tester.testTextInput.isVisible, isFalse);
      expect(find.text('문구 2/10'), findsOneWidget);
      expect(_orderOf(tester, ['하나', '둘', '문구 추가']), ['하나', '둘', '문구 추가']);
    });

    testWidgets('추가를 연달아 눌러도 한 번만 들어가고 입력칸이 다시 열리지 않는다', (tester) async {
      await _openForm(tester, _repository([]));
      await _tap(tester, find.text('문구 추가'));
      await tester.enterText(_phraseField, '한 번만');
      await tester.pump();
      final position = tester.getCenter(find.text('추가'));
      await tester.tapAt(position);
      await tester.tapAt(position);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tapAt(position);
      await tester.tap(find.text('문구 추가'));
      await settle(tester);
      expect(find.text('한 번만'), findsOneWidget);
      expect(find.text('문구 1/10'), findsOneWidget);
      expect(find.byType(TextField), findsOneWidget);
    });

    testWidgets('취소하면 적던 내용을 버린다', (tester) async {
      await _openForm(tester, _repository(['하나']));
      await _tap(tester, find.text('문구 추가'));
      await tester.enterText(_phraseField, '버릴 문구');
      await tester.pump();
      await _tap(tester, find.text('취소'));
      expect(find.text('문구 1/10'), findsOneWidget);
      expect(find.text('버릴 문구'), findsNothing);
      await _tap(tester, find.text('문구 추가'));
      expect(find.text('0/100'), findsOneWidget);
    });

    testWidgets('10개면 추가를 누를 수 없고, 하나를 지우면 다시 누를 수 있다', (tester) async {
      await _openForm(
        tester,
        _repository([for (var i = 0; i < 10; i++) '문$i']),
      );
      expect(find.text('문구 10/10'), findsOneWidget);
      await _revealAddRow(tester);
      expect(
        tester.getSemantics(find.text('문구 추가')),
        isSemantics(isButton: true, hasEnabledState: true, isEnabled: false),
      );
      await _tap(tester, find.text('문구 추가'));
      expect(find.byType(ReplyPhraseRow), findsNothing);
      expect(find.byType(ReplyToast), findsNothing);

      await _tap(tester, find.text('문9'));
      await _tap(tester, find.widgetWithText(ReplyButton, '삭제'));
      await _tap(tester, find.text('문구 추가'));
      expect(find.byType(ReplyPhraseRow), findsOneWidget);
    });

    testWidgets('누른 문구만 그 자리에서 고친다', (tester) async {
      final repository = _repository(['같음', '가운데', '같음']);
      await _openForm(tester, repository);
      await _tap(tester, find.text('가운데'));
      expect(tester.widget<TextField>(_phraseField).controller!.text, '가운데');
      expect(find.text('3/100'), findsOneWidget);
      await tester.enterText(_phraseField, '바꿈');
      await tester.pump();
      await _tap(tester, _saveButton);
      expect(find.byType(TextField), findsOneWidget);
      expect(repository.saveCount, 0);
      await _tap(tester, _saveButton);
      expect(repository.categories.first.phrases, const [
        Phrase(id: 'p1', text: '같음'),
        Phrase(id: 'p2', text: '바꿈'),
        Phrase(id: 'p3', text: '같음'),
      ]);
    });

    testWidgets('수정을 취소하면 원래 문구가 남고, 삭제하면 그 문구만 빠진다', (tester) async {
      final repository = _repository(['하나', '둘']);
      await _openForm(tester, repository);
      await _tap(tester, find.text('하나'));
      await tester.enterText(_phraseField, '바꾸다 만 문구');
      await tester.pump();
      await _tap(tester, find.text('취소'));
      expect(find.text('하나'), findsOneWidget);

      await _tap(tester, find.text('하나'));
      await _tap(tester, find.widgetWithText(ReplyButton, '삭제'));
      expect(find.text('하나'), findsNothing);
      expect(find.text('문구 1/10'), findsOneWidget);
      expect(repository.saveCount, 0);
    });

    testWidgets('입력칸은 하나만 열리고 적던 내용은 다른 문구를 눌러도 남는다', (tester) async {
      await _openForm(tester, _repository(['하나', '둘']));
      await _tap(tester, find.text('하나'));
      await _tap(tester, find.text('둘'));
      expect(find.byType(TextField), findsNWidgets(2));
      expect(tester.widget<TextField>(_phraseField).controller!.text, '둘');
      expect(
        tester.widget<TextField>(_phraseField).focusNode!.hasFocus,
        isTrue,
      );
      expect(find.text('하나'), findsOneWidget);

      await tester.enterText(_phraseField, '둘을 고치는 중');
      await tester.pump();
      await _tap(tester, find.text('하나'));
      await _tap(tester, find.text('문구 추가'));
      expect(find.byType(TextField), findsNWidgets(2));
      expect(find.text('둘을 고치는 중'), findsOneWidget);
    });

    testWidgets('고치는 중에 순서를 바꿔도 적던 내용이 그 문구에 남는다', (tester) async {
      final repository = _repository(['하나', '둘', '셋']);
      await _openForm(tester, repository);
      await _tap(tester, find.text('하나'));
      await tester.enterText(_phraseField, '하나 수정');
      await tester.pump();
      await _drag(tester, _handles.last, -260);
      expect(find.text('하나 수정'), findsOneWidget);
      await _tap(tester, _saveButton);
      await _tap(tester, _saveButton);
      expect(repository.categories.first.phrases, const [
        Phrase(id: 'p3', text: '셋'),
        Phrase(id: 'p1', text: '하나 수정'),
        Phrase(id: 'p2', text: '둘'),
      ]);
    });
  });

  group('카테고리 삭제', () {
    testWidgets('이름과 문구 개수를 보여 주고, 취소하면 그대로 둔다', (tester) async {
      final repository = _repository(['하나', '둘']);
      await _openForm(tester, repository);
      await _tap(tester, find.text('삭제'));
      expect(find.text("'칭찬' 카테고리를\n삭제할까요?"), findsOneWidget);
      expect(find.text('안에 있는 문구 2개도 함께 지워지고\n되돌릴 수 없어요'), findsOneWidget);
      await _tap(tester, find.text('취소'));
      expect(_form, findsOneWidget);
      expect(repository.saveCount, 0);

      await _tap(tester, find.text('삭제'));
      await _tap(tester, find.text('삭제하기'));
      expect(_list, findsOneWidget);
      expect(find.text('칭찬'), findsNothing);
      expect(repository.categories.map((item) => item.id), ['c2', 'c3']);
    });

    testWidgets('저장하기 전에 넣거나 지운 문구까지 화면과 같은 개수로 안내한다', (tester) async {
      final repository = _repository(['하나', '둘']);
      await _openForm(tester, repository);

      Future<void> expectGuide(int count, String description) async {
        expect(find.text('문구 $count/10'), findsOneWidget);
        await _tap(tester, find.text('삭제'));
        expect(find.text(description), findsOneWidget);
        await _tap(tester, find.text('취소'));
      }

      Future<void> removePhrase(String text) async {
        await _tap(tester, find.text(text));
        await _tap(tester, find.widgetWithText(ReplyButton, '삭제'));
      }

      await _tap(tester, find.text('문구 추가'));
      await tester.enterText(_phraseField, '셋');
      await tester.pump();
      await _tap(tester, find.text('추가'));
      await expectGuide(3, '안에 있는 문구 3개도 함께 지워지고\n되돌릴 수 없어요');

      await removePhrase('하나');
      await removePhrase('둘');
      await expectGuide(1, '안에 있는 문구 1개도 함께 지워지고\n되돌릴 수 없어요');

      await removePhrase('셋');
      await expectGuide(0, '삭제하면 되돌릴 수 없어요');

      // 안내를 보고 취소한 것만으로는 저장된 문구가 바뀌지 않는다.
      expect(repository.saveCount, 0);
      expect(repository.categories.first.phrases, hasLength(2));
      await _tap(tester, find.text('삭제'));
      await _tap(tester, find.text('삭제하기'));
      expect(_list, findsOneWidget);
      expect(repository.categories.map((item) => item.id), ['c2', 'c3']);
    });

    testWidgets('팝업 버튼을 연달아 눌러도 아래 화면까지 닫히지 않는다', (tester) async {
      final repository = _repository(['하나']);
      await _openForm(tester, repository);
      for (final (label, screen) in [('취소', _form), ('삭제하기', _list)]) {
        await _tap(tester, find.text('삭제'));
        final position = tester.getCenter(find.text(label));
        await tester.tapAt(position);
        await tester.tapAt(position);
        await settle(tester);
        expect(screen, findsOneWidget);
      }
      expect(repository.saveCount, 1);
    });

    testWidgets('삭제하지 못하면 화면을 닫지 않고 알린다', (tester) async {
      final repository = _repository(['하나'])..failsToSave = true;
      await _openForm(tester, repository);
      await _tap(tester, find.text('삭제'));
      await tester.tap(find.text('삭제하기'));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 500));
      expect(_form, findsOneWidget);
      expect(find.text('삭제하지 못했어요. 다시 시도해 주세요'), findsOneWidget);
      expect(repository.categories, hasLength(3));
      await tester.pumpAndSettle(const Duration(seconds: 1));
    });

    testWidgets('하나만 남으면 팝업 대신 안내를 보여 준다', (tester) async {
      final repository = FakePhraseRepository(categoriesOf(1));
      await _openForm(tester, repository);
      await tester.tap(find.text('삭제'));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.byType(ReplyDialog), findsNothing);
      expect(find.text('카테고리는 최소 1개 남겨야 해요'), findsOneWidget);
      expect(repository.categories, hasLength(1));
      await tester.pumpAndSettle(const Duration(seconds: 1));
    });
  });

  group('작은 화면과 키보드', () {
    testWidgets('키보드가 올라오면 입력칸과 버튼이 그 위에 보인다', (tester) async {
      await _openForm(
        tester,
        _repository([for (var i = 0; i < 9; i++) '문구$i ${'긴 문구 ' * 10}']),
        size: const Size(375, 667),
      );
      await _revealAddRow(tester);
      await _tap(tester, find.text('문구 추가'));
      await showKeyboard(tester, height: 260);
      const keyboardTop = 667 - 260;
      expect(tester.getRect(find.text('추가')).bottom, lessThan(keyboardTop));
      // 여러 줄을 적어 입력칸이 길어져도 버튼이 보인다.
      await tester.enterText(_phraseField, '줄\n줄\n줄\n줄');
      await tester.pumpAndSettle();
      expect(tester.getRect(find.text('추가')).bottom, lessThan(keyboardTop));
      await _tap(tester, find.text('추가'));
      expect(find.text('문구 10/10'), findsNothing);
      expect(_saveButton.hitTestable(), findsOneWidget);
    });

    testWidgets('이름을 적는 동안 저장 버튼이 키보드 위에 있다', (tester) async {
      await openApp(tester, _repository([]), size: const Size(375, 667));
      await _tap(tester, find.byTooltip('카테고리 추가'));
      await showKeyboard(tester, height: 260);
      expect(_nameField.hitTestable(), findsOneWidget);
      expect(tester.getRect(_saveButton).bottom, lessThan(667 - 260));
    });

    for (final scale in [1.0, 2.0]) {
      testWidgets('320×568 화면에서 글자를 $scale배로 키워도 넘치지 않는다', (tester) async {
        final repository = FakePhraseRepository([
          categoryWith(['가' * 100, '여러 줄\n문구'], name: '가나다라마바사아자차'),
          ...categoriesOf(8).skip(1),
        ]);
        await _openForm(
          tester,
          repository,
          size: const Size(320, 568),
          textScale: scale,
        );
        await _tap(tester, find.text('삭제'));
        expect(find.byType(ReplyDialog), findsOneWidget);
        await tester.ensureVisible(find.text('취소'));
        await _tap(tester, find.text('취소'));
        await _revealAddRow(tester);
        await _tap(tester, find.text('문구 추가'));
        await showKeyboard(tester, height: 216);
        expect(tester.takeException(), isNull);
        expect(find.text('추가').hitTestable(), findsOneWidget);
      });
    }
  });
}
