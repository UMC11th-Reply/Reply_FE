import 'package:flutter_riverpod/flutter_riverpod.dart';

final bannedWordsRepositoryProvider = Provider(
  (ref) => BannedWordsRepository(),
);

/// 앱 실행 중에만 저장하는 목데이터.
class BannedWordsRepository {
  List<String> _words = const ['무조건', '100% 환불', '공짜'];

  List<String> get words => _words;

  void save(List<String> words) {
    _words = List.unmodifiable(words);
  }
}
