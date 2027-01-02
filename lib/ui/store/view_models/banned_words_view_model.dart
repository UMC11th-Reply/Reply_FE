import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/widgets.dart' show StringCharacters;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:reply/data/repositories/banned_words_repository.dart';

final bannedWordsProvider =
    NotifierProvider.autoDispose<BannedWordsViewModel, List<String>>(
      BannedWordsViewModel.new,
    );

enum BannedWordAddResult { added, empty, tooLong, duplicate, full }

class BannedWordsViewModel extends Notifier<List<String>> {
  static const maxLength = 15;
  static const maxCount = 50;

  @override
  List<String> build() => ref.watch(bannedWordsRepositoryProvider).words;

  bool get isDirty =>
      !listEquals(state, ref.read(bannedWordsRepositoryProvider).words);

  BannedWordAddResult add(String input) {
    final word = input.trim();
    if (word.isEmpty) return BannedWordAddResult.empty;
    if (input.characters.length > maxLength) return BannedWordAddResult.tooLong;
    if (state.length >= maxCount) return BannedWordAddResult.full;
    if (state.contains(word)) return BannedWordAddResult.duplicate;
    state = [...state, word];
    return BannedWordAddResult.added;
  }

  void remove(String word) {
    state = state.where((item) => item != word).toList();
  }

  void save() => ref.read(bannedWordsRepositoryProvider).save(state);
}
