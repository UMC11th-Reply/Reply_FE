import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/repositories/phrase_repository.dart';
import '../../../domain/models/phrase_category.dart';

/// 마이와 기본 문구 관리 화면이 함께 보는 카테고리 목록.
///
/// 바꾸는 함수는 저장했으면 true, 실패했거나 제한에 걸려 그대로 두었으면 false,
/// 앞선 저장이 끝나지 않아 무시했으면 null을 돌려준다.
class PhraseCategoriesViewModel extends AsyncNotifier<List<PhraseCategory>> {
  bool _isSaving = false;

  @override
  Future<List<PhraseCategory>> build() =>
      ref.watch(phraseRepositoryProvider).fetch();

  /// 같은 ID가 있으면 그 자리에서 바꾸고 없으면 맨 뒤에 더한다.
  Future<bool?> upsert(PhraseCategory category) => _commit((categories) {
    if (!category.isValid) return null;
    final index = categories.indexWhere((item) => item.id == category.id);
    if (index >= 0) return [...categories]..[index] = category;
    if (categories.length >= phraseCategoryMaxCount) return null;
    return [...categories, category];
  });

  Future<bool?> remove(String id) => _commit((categories) {
    final rest = [...categories.where((category) => category.id != id)];
    return rest.length < phraseCategoryMinCount ? null : rest;
  });

  /// newIndex는 옮길 카테고리를 뺀 목록에서의 위치다.
  Future<bool?> move(int oldIndex, int newIndex) => _commit((categories) {
    final moved = [...categories];
    return moved..insert(newIndex, moved.removeAt(oldIndex));
  });

  /// [change]가 null을 돌려주면 바꾸지 않는다.
  Future<bool?> _commit(
    List<PhraseCategory>? Function(List<PhraseCategory> categories) change,
  ) async {
    final previous = state.value;
    if (previous == null || _isSaving) return null;
    final next = change(previous);
    if (next == null) return false;
    _isSaving = true;
    state = AsyncData(next);
    try {
      await ref.read(phraseRepositoryProvider).save(next);
      return true;
    } catch (_) {
      if (ref.mounted) state = AsyncData(previous);
      return false;
    } finally {
      _isSaving = false;
    }
  }
}

final phraseCategoriesViewModelProvider =
    AsyncNotifierProvider<PhraseCategoriesViewModel, List<PhraseCategory>>(
      PhraseCategoriesViewModel.new,
      retry: (_, _) => null,
    );
