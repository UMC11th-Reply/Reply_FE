import 'package:flutter/widgets.dart' show StringCharacters;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:reply/data/repositories/tone_repository.dart';
import 'package:reply/domain/models/reply_tone.dart';

final toneRepositoryProvider = Provider<ToneRepository>(
  (ref) => const MockToneRepository(),
);

final toneViewModelProvider = NotifierProvider<ToneViewModel, ToneState>(
  ToneViewModel.new,
);

typedef ToneSample = ({int id, String text});

enum SampleResult { saved, duplicate, full, invalid }

class ToneState {
  static const maxSamples = 20;
  static const maxLength = 100;

  const ToneState._(
    this.selected,
    this.reflect,
    this.manualReplies,
    this.replies,
  );

  factory ToneState({
    ReplyTone selected = ReplyTone.friendly,
    bool reflect = true,
    List<ToneSample> manualReplies = const [],
    required List<String> acceptedReplies,
  }) {
    final replies = List<String>.unmodifiable([
      if (reflect) ...acceptedReplies,
      for (final sample in manualReplies) sample.text,
    ]);
    if (selected == ReplyTone.personal && replies.isEmpty) {
      selected = ReplyTone.friendly;
    }
    return ToneState._(
      selected,
      reflect,
      List.unmodifiable(manualReplies),
      replies,
    );
  }

  final ReplyTone selected;
  final bool reflect;
  final List<ToneSample> manualReplies;
  final List<String> replies;

  bool get isFull => manualReplies.length >= maxSamples;
  bool get personalAvailable => replies.isNotEmpty;
}

class ToneViewModel extends Notifier<ToneState> {
  int _nextId = 0;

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

  SampleResult addReply(String text) => _save(text);

  SampleResult editReply(int id, String text) => _save(text, id: id);

  SampleResult _save(String input, {int? id}) {
    final text = input.trim();
    final samples = state.manualReplies;
    if (text.isEmpty || input.characters.length > ToneState.maxLength) {
      return SampleResult.invalid;
    }
    if (samples.any((item) => item.id != id && item.text == text)) {
      return SampleResult.duplicate;
    }
    if (id == null) {
      if (state.isFull) return SampleResult.full;
      _update(manualReplies: [...samples, (id: _nextId++, text: text)]);
    } else {
      if (!samples.any((item) => item.id == id)) return SampleResult.invalid;
      _update(
        manualReplies: [
          for (final item in samples)
            item.id == id ? (id: id, text: text) : item,
        ],
      );
    }
    return SampleResult.saved;
  }

  void removeReply(int id) => _update(
    manualReplies: [
      for (final item in state.manualReplies)
        if (item.id != id) item,
    ],
  );

  void _update({
    ReplyTone? selected,
    bool? reflect,
    List<ToneSample>? manualReplies,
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
