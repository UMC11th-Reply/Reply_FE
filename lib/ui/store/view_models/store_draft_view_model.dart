import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 저장된 값과 화면에서 고치는 중인 값을 함께 들고 있는 입력 상태.
@immutable
class StoreDraft<T> {
  const StoreDraft({
    required this.saved,
    required this.value,
    required this.canSave,
    required this.isDirty,
    this.isSaving = false,
    this.saveFailed = false,
  });

  final T saved;
  final T value;
  final bool canSave;
  final bool isDirty;
  final bool isSaving;
  final bool saveFailed;
}

/// 가게 정보 화면이 함께 쓰는 불러오기, 수정, 저장 흐름.
abstract class StoreDraftViewModel<T> extends AsyncNotifier<StoreDraft<T>> {
  Future<T> load();
  Future<void> persist(T value);
  T normalize(T value) => value;
  bool isValid(T value) => true;
  bool isSame(T a, T b) => a == b;

  @override
  Future<StoreDraft<T>> build() async {
    final value = await load();
    return _draft(value, value);
  }

  StoreDraft<T> _draft(
    T saved,
    T value, {
    bool isSaving = false,
    bool saveFailed = false,
  }) => StoreDraft(
    saved: saved,
    value: value,
    canSave: isValid(normalize(value)) && !isSaving,
    isDirty: !isSame(saved, value),
    isSaving: isSaving,
    saveFailed: saveFailed,
  );

  @protected
  void edit(T Function(T value) change) {
    final draft = state.value;
    if (draft == null || draft.isSaving) return;
    state = AsyncData(_draft(draft.saved, change(draft.value)));
  }

  /// 저장했으면 true. 저장 중이거나 필수 값이 비었거나 실패하면 false.
  Future<bool> save() async {
    final draft = state.value;
    if (draft == null || !draft.canSave) return false;
    final value = normalize(draft.value);
    state = AsyncData(_draft(draft.saved, draft.value, isSaving: true));
    try {
      await persist(value);
      if (ref.mounted) state = AsyncData(_draft(value, value));
      return true;
    } catch (_) {
      if (ref.mounted) {
        state = AsyncData(_draft(draft.saved, draft.value, saveFailed: true));
      }
      return false;
    }
  }
}
