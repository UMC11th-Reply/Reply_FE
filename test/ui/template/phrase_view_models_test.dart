import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reply/data/repositories/phrase_repository.dart';
import 'package:reply/domain/models/phrase_category.dart';
import 'package:reply/ui/template/view_models/phrase_account_view_model.dart';
import 'package:reply/ui/template/view_models/phrase_categories_view_model.dart';
import 'package:reply/ui/template/view_models/phrase_category_form_view_model.dart';

import 'phrase_test_support.dart';

NotifierProvider<PhraseCategoryFormViewModel, PhraseCategoryFormState> _formOf(
  String? id,
) => phraseCategoryFormViewModelProvider((
  accountId: testAccountId,
  categoryId: id,
));

void main() {
  final categoriesProvider = phraseCategoriesViewModelProvider(testAccountId);
  late FakePhraseRepository repository;
  late ProviderContainer container;

  Future<void> start(List<PhraseCategory> categories) async {
    repository = FakePhraseRepository(categories);
    container = ProviderContainer.test(
      overrides: [phraseRepositoryProvider.overrideWithValue(repository)],
    );
    await container.read(phraseAccountProvider.future);
    await container.read(categoriesProvider.future);
  }

  PhraseCategoriesViewModel list() =>
      container.read(categoriesProvider.notifier);
  List<PhraseCategory> shown() =>
      container.read(categoriesProvider).requireValue;
  List<String> ids() => [for (final item in shown()) item.id];

  /// 화면처럼 폼을 열어 둔다.
  PhraseCategoryFormViewModel open(String? id) {
    final provider = _formOf(id);
    container.listen(provider, (_, _) {});
    return container.read(provider.notifier);
  }

  PhraseCategoryFormState form(String? id) => container.read(_formOf(id));

  group('카테고리 목록', () {
    test('추가는 맨 뒤에, 수정은 그 자리에 저장한다', () async {
      await start(categoriesOf(2));
      const added = PhraseCategory(id: 'new', name: '새 분류');
      expect(await list().upsert(added), isTrue);
      const edited = PhraseCategory(id: 'c1', name: '바꾼 이름');
      expect(await list().upsert(edited), isTrue);
      expect(shown().map((item) => item.name), ['바꾼 이름', '분류2', '새 분류']);
      expect(repository.categories, shown());
    });

    test('8개면 더 추가하지 않지만 수정은 한다', () async {
      await start(categoriesOf(8));
      const added = PhraseCategory(id: 'new', name: '새 분류');
      expect(await list().upsert(added), isFalse);
      expect(shown(), hasLength(8));
      expect(repository.saveCount, 0);
      const edited = PhraseCategory(id: 'c8', name: '수정');
      expect(await list().upsert(edited), isTrue);
    });

    test('이름이나 문구가 제한을 넘으면 저장하지 않는다', () async {
      await start(categoriesOf(1));
      for (final invalid in [
        const PhraseCategory(id: 'new', name: ' '),
        PhraseCategory(id: 'new', name: '가' * 11),
        categoryWith(['가' * 101]),
        categoryWith([for (var i = 0; i < 11; i++) '문구']),
      ]) {
        expect(await list().upsert(invalid), isFalse);
      }
      expect(repository.saveCount, 0);
    });

    test('삭제하고 마지막 하나는 남긴다', () async {
      await start(categoriesOf(2));
      expect(await list().remove('c1'), isTrue);
      expect(await list().remove('c2'), isFalse);
      expect(ids(), ['c2']);
      expect(repository.categories.single.id, 'c2');
    });

    test('아래로도 위로도 옮긴다', () async {
      await start(categoriesOf(4));
      await list().move(0, 3);
      expect(ids(), ['c2', 'c3', 'c4', 'c1']);
      await list().move(2, 0);
      expect(ids(), ['c4', 'c2', 'c3', 'c1']);
      expect(repository.categories, shown());
    });

    test('저장에 실패하면 이전 목록으로 되돌린다', () async {
      await start(categoriesOf(3));
      repository.failsToSave = true;
      expect(await list().move(0, 2), isFalse);
      expect(await list().remove('c1'), isFalse);
      expect(ids(), ['c1', 'c2', 'c3']);
    });

    test('저장이 끝나기 전의 변경은 무시해 순서가 뒤바뀌지 않는다', () async {
      await start(categoriesOf(3));
      final gate = Completer<void>();
      repository.saveGate = gate.future;
      final first = list().move(0, 2);
      expect(await list().remove('c2'), isNull);
      gate.complete();
      expect(await first, isTrue);
      expect(repository.saveCount, 1);
      expect(ids(), ['c2', 'c3', 'c1']);
      expect(repository.categories, shown());
    });

    test('불러오지 못하면 오류로 남고 다시 불러올 수 있다', () async {
      repository = FakePhraseRepository()..failsToFetch = true;
      container = ProviderContainer.test(
        overrides: [phraseRepositoryProvider.overrideWithValue(repository)],
      );
      final provider = categoriesProvider;
      container.listen(provider, (_, _) {});
      await expectLater(
        container.read(provider.future),
        throwsA(isA<StateError>()),
      );
      expect(await list().move(0, 1), isNull);
      repository.failsToFetch = false;
      container.invalidate(provider);
      expect(await container.read(provider.future), hasLength(4));
    });
  });

  group('카테고리 폼', () {
    test('이름이 있어야 저장할 수 있고 문구는 없어도 된다', () async {
      await start(categoriesOf(1));
      final viewModel = open(null);
      expect(form(null).canSave, isFalse);
      viewModel.changeName('   ');
      expect(form(null).canSave, isFalse);
      expect(await viewModel.save(), isFalse);
      viewModel.changeName('가' * 11);
      expect(form(null).canSave, isFalse);
      viewModel.changeName(' 배달 지연 ');
      expect(await viewModel.save(), isTrue);
      expect(shown().last.name, '배달 지연');
      expect(shown().last.phrases, isEmpty);
    });

    test('저장하기 전에는 원본을 바꾸지 않는다', () async {
      final original = categoryWith(['하나', '둘']);
      await start([original, ...categoriesOf(2).skip(1)]);
      final viewModel = open('c1')
        ..changeName('다른 이름')
        ..addPhrase('셋')
        ..updatePhrase('p1', '바꾼 문구')
        ..movePhrase(0, 2);
      expect(form('c1').isDirty, isTrue);
      expect(shown().first, same(original));
      expect(original.phrases.map((item) => item.text), ['하나', '둘']);
      expect(repository.saveCount, 0);

      expect(await viewModel.save(), isTrue);
      expect(repository.saveCount, 1);
      expect(shown().first.name, '다른 이름');
      expect(shown().first.phrases.map((item) => item.text), [
        '둘',
        '셋',
        '바꾼 문구',
      ]);
    });

    test('원래대로 돌려놓으면 바꾸지 않은 것으로 본다', () async {
      await start([
        categoryWith(['하나', '둘']),
      ]);
      open('c1')
        ..changeName('다른 이름')
        ..changeName('칭찬')
        ..movePhrase(0, 1)
        ..movePhrase(1, 0);
      expect(form('c1').isDirty, isFalse);
    });

    test('문구는 공백, 100자 초과, 10개 초과를 막는다', () async {
      await start([categoryWith([])]);
      final viewModel = open('c1');
      expect(viewModel.addPhrase(' \n '), isFalse);
      expect(viewModel.addPhrase('가' * 101), isFalse);
      for (var i = 0; i < 10; i++) {
        expect(viewModel.addPhrase('  문구  '), isTrue);
      }
      expect(form('c1').isFull, isTrue);
      expect(viewModel.addPhrase('넘침'), isFalse);
      expect(form('c1').phrases, hasLength(10));
      expect(form('c1').phrases.first.text, '문구');
      final id = form('c1').phrases.first.id;
      expect(viewModel.updatePhrase(id, ''), isFalse);
      expect(viewModel.updatePhrase(id, '가' * 101), isFalse);
      expect(form('c1').phrases.first.text, '문구');
    });

    test('내용이 같은 문구도 ID로 구분해 수정하고 옮긴다', () async {
      await start([
        categoryWith(['같음', '같음', '같음']),
      ]);
      final viewModel = open('c1')..movePhrase(2, 0);
      expect(form('c1').phrases.map((item) => item.id), ['p3', 'p1', 'p2']);
      viewModel.updatePhrase('p1', '바꿈');
      expect(form('c1').phrases, const [
        Phrase(id: 'p3', text: '같음'),
        Phrase(id: 'p1', text: '바꿈'),
        Phrase(id: 'p2', text: '같음'),
      ]);
      viewModel.removePhrase('p3');
      expect(form('c1').phrases.map((item) => item.id), ['p1', 'p2']);
      await viewModel.save();
      expect(repository.categories.single.phrases, form('c1').phrases);
    });

    test('저장에 실패하면 적은 내용을 남기고 다시 저장할 수 있다', () async {
      await start(categoriesOf(1));
      repository.failsToSave = true;
      final viewModel = open('c1')..changeName('새 이름');
      expect(await viewModel.save(), isFalse);
      expect(form('c1').saveFailed, isTrue);
      expect(form('c1').name, '새 이름');
      expect(shown().single.name, '분류1');
      repository.failsToSave = false;
      expect(await viewModel.save(), isTrue);
      expect(form('c1').saveFailed, isFalse);
      expect(shown().single.name, '새 이름');
    });

    test('저장하는 동안에는 다시 저장하거나 고치지 않는다', () async {
      await start(categoriesOf(1));
      final gate = Completer<void>();
      repository.saveGate = gate.future;
      final viewModel = open(null)..changeName('새 분류');
      final saving = viewModel.save();
      expect(form(null).canSave, isFalse);
      expect(await viewModel.save(), isFalse);
      viewModel.changeName('바뀌면 안 됨');
      expect(viewModel.addPhrase('바뀌면 안 됨'), isFalse);
      gate.complete();
      expect(await saving, isTrue);
      expect(repository.saveCount, 1);
      expect(shown().map((item) => item.name), ['분류1', '새 분류']);
    });

    test('삭제는 카테고리와 문구를 함께 지우고 마지막 하나는 막는다', () async {
      await start([
        categoryWith(['하나']),
        ...categoriesOf(2).skip(1),
      ]);
      expect(await open('c1').delete(), isTrue);
      expect(ids(), ['c2']);
      final last = open('c2');
      expect(last.canDelete, isFalse);
      expect(await last.delete(), isFalse);
      expect(ids(), ['c2']);
    });
  });
}
