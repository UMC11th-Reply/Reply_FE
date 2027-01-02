import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:reply/data/repositories/phrase_repository.dart';
import 'package:reply/data/services/phrase_store.dart';
import 'package:reply/domain/models/phrase_account.dart';
import 'package:reply/domain/models/phrase_category.dart';
import 'package:shared_preferences/shared_preferences.dart';
// 테스트용 메모리 저장소만 쓰므로 직접 의존성으로 추가하지 않는다.
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  setUp(
    () => SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty(),
  );
  tearDown(() => SharedPreferencesAsyncPlatform.instance = null);

  const user = 'user-1';

  // 앱을 다시 켠 것처럼 매번 새로 만든다.
  PhraseRepository open() => LocalPhraseRepository(PhraseStore());

  void expectSame(List<PhraseCategory> actual, List<PhraseCategory> expected) {
    expect(actual.map((item) => item.id), expected.map((item) => item.id));
    expect(actual.map((item) => item.name), expected.map((item) => item.name));
    expect(
      actual.map((item) => item.phrases),
      expected.map((item) => item.phrases),
    );
  }

  test('처음 쓰는 계정에는 확정된 문구 8개를 저장하지 않고 보여 준다', () async {
    final categories = await open().fetch(user);
    expect(
      {
        for (final item in categories)
          item.name: [for (final phrase in item.phrases) phrase.text],
      },
      {
        '칭찬': ['맛있게 드셔 주셔서 감사해요! 또 찾아 주세요 :)', '좋은 리뷰 남겨 주셔서 힘이 나요. 감사합니다!'],
        '불만': [
          '불편을 드려 정말 죄송합니다. 말씀해 주신 부분은 바로 확인하겠습니다.',
          '기대에 미치지 못해 죄송합니다. 더 나은 모습으로 보답하겠습니다.',
        ],
        '요구': [
          '소중한 의견 감사합니다. 말씀해 주신 내용은 꼭 살펴보겠습니다.',
          '좋은 제안 고맙습니다. 반영할 수 있는지 확인해 보겠습니다.',
        ],
        '재주문 감사': [
          '다시 찾아 주셔서 정말 감사합니다. 늘 한결같이 준비하겠습니다.',
          '또 들러 주셔서 힘이 납니다. 다음에도 잘 부탁드려요 :)',
        ],
      },
    );
    expect(categories.map((item) => item.name), ['칭찬', '불만', '요구', '재주문 감사']);
    expect(categories.every((item) => item.isValid), isTrue);
    expect(await PhraseStore().readCategories(user), isNull);
  });

  test('키보드에 넣어 둔 초기 문구와 이름, 내용, 순서가 같다', () {
    final source = File(
      'ios/ReplyKeyboard/Components/Sources/ReplyKeyboardUI/Phrases.swift',
    ).readAsStringSync();
    final defaults = source.substring(source.indexOf('static let defaults'));
    final literals = RegExp('"([^"]*)"').allMatches(defaults).map((m) => m[1]);
    expect(literals, [
      for (final category in defaultPhraseCategories) ...[
        category.name,
        for (final phrase in category.phrases) phrase.text,
      ],
    ]);
  });

  test('저장한 카테고리와 문구를 순서까지 다시 읽는다', () async {
    const categories = [
      PhraseCategory(
        id: 'b',
        name: '감사 🙏',
        phrases: [
          Phrase(id: '2', text: '같은 문구'),
          Phrase(id: '1', text: '같은 문구'),
          Phrase(id: '3', text: '여러 줄\n"따옴표" 👨‍👩‍👧'),
        ],
      ),
      PhraseCategory(id: 'a', name: '빈 카테고리'),
    ];
    await open().save(user, categories);
    expectSame(await open().fetch(user), categories);
  });

  test('버전과 함께 키보드도 읽을 수 있는 JSON으로 저장한다', () async {
    await open().save(user, const [
      PhraseCategory(
        id: 'a',
        name: '칭찬',
        phrases: [Phrase(id: '1', text: '감사합니다')],
      ),
    ]);
    expect(jsonDecode((await PhraseStore().readCategories(user))!), {
      'version': 1,
      'categories': [
        {
          'id': 'a',
          'name': '칭찬',
          'phrases': [
            {'id': '1', 'text': '감사합니다'},
          ],
        },
      ],
    });
  });

  test('예시를 줄여 저장하면 다시 실행해도 예시로 돌아가지 않는다', () async {
    await open().save(user, [defaultPhraseCategories.last]);
    expectSame(await open().fetch(user), [defaultPhraseCategories.last]);
  });

  for (final (name, saved) in [
    ('JSON이 아닌 값', '{깨진 값'),
    ('빈 문자열', ''),
    ('다른 모양', '[1, 2]'),
    ('모르는 버전', '{"version": 99, "categories": []}'),
    ('카테고리가 없는 값', '{"version": 1, "categories": []}'),
    ('읽을 수 있는 카테고리가 없는 값', '{"version": 1, "categories": [null, {"name": 3}]}'),
  ]) {
    test('손상된 데이터면 예시를 보여 준다: $name', () async {
      await PhraseStore().writeCategories(user, saved);
      expectSame(await open().fetch(user), defaultPhraseCategories);
    });
  }

  test('일부만 손상됐으면 읽을 수 있는 항목을 살린다', () async {
    await PhraseStore().writeCategories(
      user,
      jsonEncode({
        'version': 1,
        'categories': [
          {'id': 'a', 'name': '  ', 'phrases': <Object>[]},
          {
            'id': 'b',
            'name': '정상',
            'phrases': [
              {'id': '1', 'text': '남는 문구'},
              {'id': '2', 'text': 7},
              '문자열',
            ],
          },
        ],
      }),
    );
    final category = (await open().fetch(user)).single;
    expect(category.name, '정상');
    expect(category.phrases, const [Phrase(id: '1', text: '남는 문구')]);
  });

  test('ID가 없거나 겹치면 새 ID를 만들어 항목을 모두 살린다', () async {
    await PhraseStore().writeCategories(
      user,
      jsonEncode({
        'version': 1,
        'categories': [
          for (final id in ['same', 'same', null])
            {
              'id': id,
              'name': '이름',
              'phrases': [
                {'id': 'p', 'text': '문구'},
                {'text': '문구'},
              ],
            },
        ],
      }),
    );
    final categories = await open().fetch(user);
    expect(categories, hasLength(3));
    final ids = [
      for (final category in categories) ...[
        category.id,
        ...category.phrases.map((phrase) => phrase.id),
      ],
    ];
    expect(ids, hasLength(9));
    expect(ids.toSet(), hasLength(9));
  });

  test('계정 상태를 키보드도 읽을 수 있는 JSON으로 저장하고 다시 읽는다', () async {
    expect(await open().fetchAccount(), const PhraseAccount.signedOut());
    for (final (account, json) in [
      (
        const PhraseAccount.signedIn('1'),
        {'version': 1, 'accountId': '1', 'expired': false},
      ),
      (
        const PhraseAccount.expired('1'),
        {'version': 1, 'accountId': '1', 'expired': true},
      ),
      (
        const PhraseAccount.signedOut(),
        {'version': 1, 'accountId': null, 'expired': false},
      ),
    ]) {
      await open().saveAccount(account);
      expect(jsonDecode((await PhraseStore().readAccount())!), json);
      expect(await open().fetchAccount(), account);
    }
  });

  for (final saved in [
    '{깨진 값',
    '[1]',
    '{"version": 99, "accountId": "1", "expired": false}',
    '{"version": 1, "accountId": "", "expired": false}',
    '{"version": 1, "accountId": 1, "expired": false}',
  ]) {
    test('계정 상태를 읽을 수 없으면 로그아웃으로 본다: $saved', () async {
      await PhraseStore().writeAccount(saved);
      expect(await open().fetchAccount(), const PhraseAccount.signedOut());
    });
  }

  test('ID에 구분자가 들어 있어도 계정마다 따로 저장한다', () async {
    const ids = ['a', 'a/b', 'a%2Fb', 'a/b 가'];
    for (final id in ids) {
      await open().save(id, [PhraseCategory(id: id, name: '분류')]);
    }
    for (final id in ids) {
      expect((await open().fetch(id)).single.id, id);
    }
    // 키보드의 `SavedPhrases.swift`가 읽는 키와 같아야 한다.
    expect(
      await SharedPreferencesAsync().containsKey(
        'phrase_categories/a%2Fb%20%EA%B0%80',
      ),
      isTrue,
    );
  });

  test('글자 수는 사람이 세는 단위로 센다', () {
    const family = '👨‍👩‍👧';
    expect(PhraseCategory.isValidName(family * 10), isTrue);
    expect(PhraseCategory.isValidName(family * 11), isFalse);
    expect(Phrase.isValidText('가' * 100), isTrue);
    expect(Phrase.isValidText('가' * 101), isFalse);
    expect(Phrase.isValidText(' \n '), isFalse);
  });
}
