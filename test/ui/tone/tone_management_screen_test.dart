import 'package:flutter/cupertino.dart' show CupertinoSwitch;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reply/data/repositories/tone_repository.dart';
import 'package:reply/domain/models/reply_tone.dart';
import 'package:reply/ui/core/reply_feedback.dart';
import 'package:reply/ui/tone/view_models/tone_view_model.dart';
import 'package:reply/ui/tone/views/tone_management_screen.dart';

import '../core/widget_support.dart';

class _Repository implements ToneRepository {
  const _Repository(this.acceptedReplies);

  @override
  final List<String> acceptedReplies;
}

void main() {
  setUpAll(loadFont);

  ProviderContainer withAccepted() => ProviderContainer.test(
    overrides: [
      toneRepositoryProvider.overrideWithValue(const _Repository(['채택한 답글'])),
    ],
  );

  test('채택한 답글이 없어도 직접 추가하면 스위치와 관계없이 내 말투를 유지한다', () {
    final container = ProviderContainer.test(
      overrides: [
        toneRepositoryProvider.overrideWithValue(const _Repository([])),
      ],
    );
    final model = container.read(toneViewModelProvider.notifier);
    ToneState current() => container.read(toneViewModelProvider);
    expect(current().reflect, isTrue);
    expect(current().personalAvailable, isFalse);
    model.select(ReplyTone.personal);
    expect(current().selected, ReplyTone.friendly);

    model.addReply('또 뵐게요!');
    model.select(ReplyTone.personal);
    for (final enabled in [false, true, false]) {
      model.toggle(enabled);
      expect(current().personalAvailable, isTrue);
      expect(current().selected, ReplyTone.personal);
      expect(container.read(toneViewModelProvider).replies, ['또 뵐게요!']);
    }
  });

  test('직접 추가한 답글이 있으면 채택 답글만 제외하고 내 말투 선택은 유지한다', () {
    final container = withAccepted();
    final model = container.read(toneViewModelProvider.notifier);
    model.addReply('항상 고맙습니다.');
    model.select(ReplyTone.personal);
    model.toggle(false);
    expect(container.read(toneViewModelProvider).replies, ['항상 고맙습니다.']);
    expect(container.read(toneViewModelProvider).selected, ReplyTone.personal);
    model.toggle(true);
    expect(container.read(toneViewModelProvider).replies, [
      ...container.read(toneRepositoryProvider).acceptedReplies,
      '항상 고맙습니다.',
    ]);
  });

  test('마지막 학습 답글이 사라질 때 내 말투만 친근함으로 전환한다', () {
    final container = withAccepted();
    final model = container.read(toneViewModelProvider.notifier);
    for (final tone in ReplyTone.values) {
      model.toggle(true);
      model.select(tone);
      model.toggle(false);
      final state = container.read(toneViewModelProvider);
      expect(state.personalAvailable, isFalse);
      expect(
        state.selected,
        tone == ReplyTone.personal ? ReplyTone.friendly : tone,
      );
    }
  });

  test('채택한 답글이 사라졌다가 돌아와도 기본 말투는 친근함으로 유지한다', () async {
    final container = ProviderContainer.test(
      overrides: [
        toneRepositoryProvider.overrideWithValue(const _Repository(['감사합니다.'])),
      ],
    );
    final model = container.read(toneViewModelProvider.notifier);
    model.select(ReplyTone.personal);
    expect(container.read(toneViewModelProvider).selected, ReplyTone.personal);
    for (final replies in [
      <String>[],
      ['또 오세요!'],
    ]) {
      container.updateOverrides([
        toneRepositoryProvider.overrideWithValue(_Repository(replies)),
      ]);
      await container.pump();
      final state = container.read(toneViewModelProvider);
      expect(state.personalAvailable, replies.isNotEmpty);
      expect(state.selected, ReplyTone.friendly);
    }
  });

  testWidgets('비활성 내 말투를 다시 누르면 안내가 나타나고 직접 추가하면 사용할 수 있다', (tester) async {
    final container = ProviderContainer.test();
    await mount(
      tester,
      UncontrolledProviderScope(
        container: container,
        child: const ToneManagementScreen(),
      ),
    );
    Future<void> tap(Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.pumpAndSettle();
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    final personal = find.text('내 말투');
    final toggle = find.byType(CupertinoSwitch);
    final toast = find.byType(ReplyToast);
    await tester.ensureVisible(toggle);
    await tester.pumpAndSettle();
    await tester.tap(toggle);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1900));
    expect(toast, findsOneWidget);
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpAndSettle();
    expect(toast, findsNothing);
    await tap(toggle);
    expect(container.read(toneViewModelProvider).reflect, isTrue);
    expect(container.read(toneViewModelProvider).personalAvailable, isFalse);
    await tap(personal);
    expect(toast, findsOneWidget);
    expect(container.read(toneViewModelProvider).selected, ReplyTone.friendly);
    await tap(find.text('+ 답글 추가'));
    await tester.enterText(find.byType(TextField), '다음에도 또 찾아주세요.');
    await tap(find.text('추가'));
    await tap(personal);
    await tap(toggle);
    await tap(toggle);
    expect(toast, findsNothing);
    expect(container.read(toneViewModelProvider).selected, ReplyTone.personal);
    expect(find.text('다음에도 또 찾아주세요.'), findsOneWidget);
  });

  test('직접 등록은 공백, 중복, 100자 초과와 21번째 등록을 막고 수정은 허용한다', () {
    final container = ProviderContainer.test();
    final model = container.read(toneViewModelProvider.notifier);
    ToneState current() => container.read(toneViewModelProvider);
    expect(current().manualReplies, isEmpty);
    expect(current().personalAvailable, isFalse);
    expect(model.addReply('   '), SampleResult.invalid);
    expect(model.addReply('가' * 101), SampleResult.invalid);
    expect(model.addReply("${'가' * 99}👍🏻"), SampleResult.invalid);
    expect(model.addReply('가' * 100), SampleResult.saved);
    for (var i = 1; i < 20; i++) {
      expect(model.addReply('답글 $i'), SampleResult.saved);
    }
    expect(model.addReply('21번째'), SampleResult.full);
    final id = current().manualReplies.first.id;
    expect(model.editReply(id, ' 답글 1 '), SampleResult.duplicate);
    expect(model.editReply(id, '   '), SampleResult.invalid);
    expect(current().manualReplies.first.text, '가' * 100);
    expect(model.editReply(id, '수정'), SampleResult.saved);
    expect(model.editReply(id, '수정'), SampleResult.saved);
    expect(current().manualReplies, hasLength(20));
  });

  Future<void> showScreen(
    WidgetTester tester,
    ProviderContainer container, {
    double scale = 1,
  }) async {
    await mount(
      tester,
      UncontrolledProviderScope(
        container: container,
        child: const ToneManagementScreen(),
      ),
      width: 320,
      scale: scale,
    );
  }

  Future<void> tapText(WidgetTester tester, String text) async {
    final finder = find.text(text);
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> swipe(WidgetTester tester, String text) async {
    final finder = find.text(text);
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.drag(finder, const Offset(-150, 0));
    await tester.pumpAndSettle();
    expect(find.text('삭제'), findsOneWidget);
  }

  testWidgets('초기에는 추가 버튼만 보이고 채택 이력이 있어도 직접 등록 목록에 섞이지 않는다', (tester) async {
    final container = withAccepted();
    await showScreen(tester, container);
    expect(find.text('채택한 답글'), findsNothing);
    expect(find.text('+ 답글 추가'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    final model = container.read(toneViewModelProvider.notifier);
    model.addReply('직접 등록');
    model.select(ReplyTone.personal);
    await tester.pumpAndSettle();
    await swipe(tester, '직접 등록');
    await tapText(tester, '삭제');
    expect(container.read(toneViewModelProvider).selected, ReplyTone.personal);
    expect(find.text('채택한 답글'), findsNothing);
    expect(find.text('+ 답글 추가'), findsOneWidget);
    model.toggle(false);
    await tester.pumpAndSettle();
    expect(container.read(toneViewModelProvider).selected, ReplyTone.friendly);
  });

  testWidgets('직접 등록과 중복 안내, 취소, 제자리 편집, 밀어서 마지막 삭제', (tester) async {
    final container = ProviderContainer.test();
    await showScreen(tester, container);
    expect(find.text('또 들러 주세요! 늘 같은 맛으로 준비할게요'), findsNothing);
    expect(find.byType(ReplyToast), findsNothing);
    final field = find.byType(TextField);
    for (final value in ['감사해요!', ' 감사해요! ']) {
      await tapText(tester, '+ 답글 추가');
      await tester.enterText(field, value);
      await tapText(tester, '추가');
    }
    expect(find.text('이미 추가한 답글이에요.'), findsOneWidget);
    expect(container.read(toneViewModelProvider).manualReplies, hasLength(1));
    await tapText(tester, '취소');
    await tapText(tester, '감사해요!');
    await tester.enterText(field, '수정된 답글');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(field, findsNothing);
    expect(find.text('수정된 답글'), findsOneWidget);
    await tapText(tester, '내 말투');
    await swipe(tester, '수정된 답글');
    expect(container.read(toneViewModelProvider).manualReplies, hasLength(1));
    await tapText(tester, '삭제');
    expect(container.read(toneViewModelProvider).manualReplies, isEmpty);
    expect(container.read(toneViewModelProvider).selected, ReplyTone.friendly);
    expect(find.text('+ 답글 추가'), findsOneWidget);
  });

  for (final length in [98, 99]) {
    testWidgets('한글 조합 중 편집 종료 시 한글 $length자 뒤 이모지를 서버 기준 100자 안에서만 온전히 저장한다', (
      tester,
    ) async {
      final container = ProviderContainer.test();
      container.read(toneViewModelProvider.notifier).addReply('기존 답글');
      await showScreen(tester, container);
      await tapText(tester, '기존 답글');

      final prefix = '가' * length;
      final withEmoji = '$prefix👍🏻';
      final expected = length == 98 ? withEmoji : prefix;
      final input = '$withEmoji나';
      tester.testTextInput.updateEditingValue(
        TextEditingValue(
          text: input,
          selection: TextSelection.collapsed(offset: input.length),
          composing: TextRange(start: withEmoji.length, end: input.length),
        ),
      );
      await tester.pump();
      expect(find.text(input), findsOneWidget);
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();

      expect(find.byType(TextField), findsNothing);
      expect(
        container.read(toneViewModelProvider).manualReplies.single.text,
        expected,
      );
    });
  }

  testWidgets('작은 화면과 큰 글꼴에서 20개가 되면 추가를 숨기고 삭제하면 다시 표시한다', (tester) async {
    final container = ProviderContainer.test();
    final model = container.read(toneViewModelProvider.notifier);
    for (var i = 1; i < 20; i++) {
      model.addReply('답글 $i');
    }
    await showScreen(tester, container, scale: 2);
    await tapText(tester, '+ 답글 추가');
    await tester.enterText(find.byType(TextField), '마지막 답글');
    await tapText(tester, '추가');
    expect(find.text('+ 답글 추가'), findsNothing);
    expect(find.textContaining('최대 20개까지'), findsOneWidget);
    await swipe(tester, '마지막 답글');
    await tapText(tester, '삭제');
    expect(find.text('+ 답글 추가'), findsOneWidget);
    expect(container.read(toneViewModelProvider).manualReplies, hasLength(19));
    expect(tester.takeException(), isNull);
  });
}
