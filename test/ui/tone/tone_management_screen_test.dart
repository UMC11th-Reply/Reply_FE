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
    final container = ProviderContainer.test();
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
    final container = ProviderContainer.test();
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
    await tap(personal);
    await tap(toggle);
    expect(toast, findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(toast, findsNothing);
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
}
