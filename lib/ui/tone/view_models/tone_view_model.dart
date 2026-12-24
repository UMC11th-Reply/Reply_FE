import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:reply/data/repositories/tone_repository.dart';
import 'package:reply/domain/models/reply_tone.dart';

final toneRepositoryProvider = Provider<ToneRepository>(
  (ref) => const MockToneRepository(),
);

final toneViewModelProvider =
    NotifierProvider.autoDispose<ToneViewModel, ToneState>(ToneViewModel.new);

class ToneState {
  const ToneState({
    this.selected = ReplyTone.friendly,
    this.reflect = true,
    this.manualReplies = const [],
    this.manualLearning = false,
  });

  final ReplyTone selected;
  final bool reflect;
  final List<String> manualReplies;
  final bool manualLearning;

  bool get personalAvailable => reflect || manualLearning;
}

class ToneViewModel extends Notifier<ToneState> {
  @override
  ToneState build() => const ToneState();

  void select(ReplyTone tone) {
    if (tone == ReplyTone.personal && !state.personalAvailable) return;
    state = ToneState(
      selected: tone,
      reflect: state.reflect,
      manualReplies: state.manualReplies,
      manualLearning: state.manualLearning,
    );
  }

  void toggle(bool value) {
    state = ToneState(
      selected: !value && state.selected == ReplyTone.personal
          ? ReplyTone.friendly
          : state.selected,
      reflect: value,
      manualReplies: state.manualReplies,
    );
  }

  void addReply(String text) {
    state = ToneState(
      selected: state.selected,
      reflect: state.reflect,
      manualReplies: [...state.manualReplies, text],
      manualLearning: true,
    );
  }
}

final toneRepliesProvider = Provider.autoDispose<List<String>>((ref) {
  final state = ref.watch(toneViewModelProvider);
  return [
    if (state.reflect) ...ref.watch(toneRepositoryProvider).acceptedReplies,
    ...state.manualReplies,
  ];
});
