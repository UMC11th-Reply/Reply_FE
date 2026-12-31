import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../domain/models/phrase_category.dart';
import 'phrase_categories_view_model.dart';

/// 저장하기 전까지 화면에서만 바뀌는 카테고리.
@immutable
class PhraseCategoryFormState {
  const PhraseCategoryFormState({
    required this.saved,
    required this.name,
    required this.phrases,
    this.isSaving = false,
    this.saveFailed = false,
  });

  /// 화면을 열 때 저장돼 있던 카테고리. 새 카테고리면 null이다.
  final PhraseCategory? saved;
  final String name;
  final List<Phrase> phrases;
  final bool isSaving;
  final bool saveFailed;

  bool get isNew => saved == null;
  bool get isFull => phrases.length >= phraseMaxCount;
  bool get canSave => !isSaving && PhraseCategory.isValidName(name);
  bool get isDirty =>
      name != (saved?.name ?? '') ||
      !listEquals(phrases, saved?.phrases ?? const []);

  PhraseCategoryFormState copyWith({
    String? name,
    List<Phrase>? phrases,
    bool? isSaving,
    bool? saveFailed,
  }) => PhraseCategoryFormState(
    saved: saved,
    name: name ?? this.name,
    phrases: phrases ?? this.phrases,
    isSaving: isSaving ?? this.isSaving,
    saveFailed: saveFailed ?? this.saveFailed,
  );
}

/// 어느 계정의 어떤 카테고리인지. categoryId가 null이면 새 카테고리다.
typedef PhraseCategoryFormArgs = ({String accountId, String? categoryId});

/// 카테고리 추가와 수정. 목록을 불러온 뒤에 연다.
class PhraseCategoryFormViewModel extends Notifier<PhraseCategoryFormState> {
  PhraseCategoryFormViewModel(this._args);
  final PhraseCategoryFormArgs _args;

  late final _list = phraseCategoriesViewModelProvider(_args.accountId);

  @override
  PhraseCategoryFormState build() {
    final saved = _categories
        .where((item) => item.id == _args.categoryId)
        .firstOrNull;
    return PhraseCategoryFormState(
      saved: saved,
      name: saved?.name ?? '',
      phrases: saved?.phrases ?? const [],
    );
  }

  List<PhraseCategory> get _categories => ref.read(_list).value ?? const [];

  bool get canDelete => _categories.length > phraseCategoryMinCount;

  void changeName(String name) => _edit(name: name);

  /// 넣었으면 true. 비었거나 길거나 가득 찼으면 넣지 않는다.
  bool addPhrase(String text) {
    if (state.isFull || !Phrase.isValidText(text)) return false;
    return _edit(
      phrases: [
        ...state.phrases,
        Phrase(id: createPhraseId(), text: text.trim()),
      ],
    );
  }

  bool updatePhrase(String id, String text) {
    if (!Phrase.isValidText(text)) return false;
    return _edit(
      phrases: [
        for (final phrase in state.phrases)
          phrase.id == id ? Phrase(id: id, text: text.trim()) : phrase,
      ],
    );
  }

  bool removePhrase(String id) =>
      _edit(phrases: [...state.phrases.where((phrase) => phrase.id != id)]);

  /// newIndex는 옮길 문구를 뺀 목록에서의 위치다.
  void movePhrase(int oldIndex, int newIndex) {
    final moved = [...state.phrases];
    _edit(phrases: moved..insert(newIndex, moved.removeAt(oldIndex)));
  }

  bool _edit({String? name, List<Phrase>? phrases}) {
    if (state.isSaving) return false;
    state = state.copyWith(name: name, phrases: phrases, saveFailed: false);
    return true;
  }

  Future<bool> save() async {
    if (!state.canSave) return false;
    final category = PhraseCategory(
      id: state.saved?.id ?? createPhraseId(),
      name: state.name.trim(),
      phrases: state.phrases,
    );
    final saved = await _run((categories) => categories.upsert(category));
    if (ref.mounted) state = state.copyWith(saveFailed: !saved);
    return saved;
  }

  Future<bool> delete() async {
    final id = state.saved?.id;
    if (id == null || state.isSaving || !canDelete) return false;
    return _run((categories) => categories.remove(id));
  }

  Future<bool> _run(
    Future<bool?> Function(PhraseCategoriesViewModel categories) action,
  ) async {
    state = state.copyWith(isSaving: true, saveFailed: false);
    final done = await action(ref.read(_list.notifier));
    if (ref.mounted) state = state.copyWith(isSaving: false);
    return done ?? false;
  }
}

final phraseCategoryFormViewModelProvider = NotifierProvider.autoDispose
    .family<
      PhraseCategoryFormViewModel,
      PhraseCategoryFormState,
      PhraseCategoryFormArgs
    >(PhraseCategoryFormViewModel.new);
