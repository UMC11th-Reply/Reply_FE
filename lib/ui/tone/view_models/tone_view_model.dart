import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:reply/data/repositories/tone_repository.dart';
import 'package:reply/domain/models/reply_tone.dart';

final toneRepositoryProvider = Provider<ToneRepository>(
  (ref) => const MockToneRepository(),
);

final toneViewModelProvider = NotifierProvider<ToneViewModel, ToneState>(
  ToneViewModel.new,
);

class ToneState {
  const ToneState._(
    this.selected,
    this.reflect,
    this.manualReplies,
    this.replies,
  );

  factory ToneState({
    ReplyTone selected = ReplyTone.friendly,
    bool reflect = true,
    List<String> manualReplies = const [],
    required List<String> acceptedReplies,
  }) {
    final replies = List<String>.unmodifiable([
      if (reflect) ...acceptedReplies,
      ...manualReplies,
    ]);
    if (selected == ReplyTone.personal && replies.isEmpty) {
      selected = ReplyTone.friendly;
    }
    return ToneState._(selected, reflect, manualReplies, replies);
  }

  final ReplyTone selected;
  final bool reflect;
  final List<String> manualReplies;
  final List<String> replies;

  bool get personalAvailable => replies.isNotEmpty;
}

class ToneViewModel extends Notifier<ToneState> {
  @override
  ToneState build() {
    ref.listen(toneRepositoryProvider, (_, next) {
      _update(acceptedReplies: next.acceptedReplies);
    });
    return ToneState(
      acceptedReplies: ref.read(toneRepositoryProvider).acceptedReplies,
    );
  }

  void select(ReplyTone tone) {
    if (tone == ReplyTone.personal && !state.personalAvailable) return;
    _update(selected: tone);
  }

  void toggle(bool value) => _update(reflect: value);

  void addReply(String text) =>
      _update(manualReplies: [...state.manualReplies, text]);

  void _update({
    ReplyTone? selected,
    bool? reflect,
    List<String>? manualReplies,
    List<String>? acceptedReplies,
  }) {
    state = ToneState(
      selected: selected ?? state.selected,
      reflect: reflect ?? state.reflect,
      manualReplies: manualReplies ?? state.manualReplies,
      acceptedReplies:
          acceptedReplies ?? ref.read(toneRepositoryProvider).acceptedReplies,
    );
  }
}
