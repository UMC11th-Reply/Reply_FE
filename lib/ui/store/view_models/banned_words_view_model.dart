import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:reply/data/repositories/banned_words_repository.dart';

final bannedWordsProvider =
    NotifierProvider.autoDispose<BannedWordsViewModel, List<String>>(
      BannedWordsViewModel.new,
    );

class BannedWordsViewModel extends Notifier<List<String>> {
  static const maxLength = 15;

  @override
  List<String> build() => ref.watch(bannedWordsRepositoryProvider).words;

  void add(String input) {
    final word = input.trim();
    if (word.isEmpty || state.contains(word)) return;
    state = [...state, word];
  }

  void remove(String word) {
    state = state.where((item) => item != word).toList();
  }

  void save() => ref.read(bannedWordsRepositoryProvider).save(state);
}
