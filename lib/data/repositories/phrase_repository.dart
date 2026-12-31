import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/models/phrase_category.dart';
import '../services/phrase_store.dart';

abstract interface class PhraseRepository {
  Future<List<PhraseCategory>> fetch();

  /// 목록 순서대로 한 번에 저장한다.
  Future<void> save(List<PhraseCategory> categories);
}

/// 기본 문구는 서버에 보내지 않고 기기에만 저장한다.
class LocalPhraseRepository implements PhraseRepository {
  LocalPhraseRepository(this._store);

  static const _version = 1;

  final PhraseStore _store;

  /// 저장한 적이 없으면 처음 보여 줄 문구를 저장하지 않고 돌려준다.
  @override
  Future<List<PhraseCategory>> fetch() async {
    final saved = await _store.read();
    if (saved == null) return defaultPhraseCategories;
    final categories = _decode(saved);
    // 카테고리는 항상 하나 이상이므로 하나도 읽지 못했으면 데이터가 손상된 것이다.
    return categories.isEmpty ? defaultPhraseCategories : categories;
  }

  @override
  Future<void> save(List<PhraseCategory> categories) =>
      _store.write(_encode(categories));

  static String _encode(List<PhraseCategory> categories) => jsonEncode({
    'version': _version,
    'categories': [
      for (final category in categories)
        {
          'id': category.id,
          'name': category.name,
          'phrases': [
            for (final phrase in category.phrases)
              {'id': phrase.id, 'text': phrase.text},
          ],
        },
    ],
  });

  /// 읽을 수 없는 항목은 건너뛰고 나머지를 살린다.
  static List<PhraseCategory> _decode(String source) {
    final Object? json;
    try {
      json = jsonDecode(source);
    } on FormatException {
      return const [];
    }
    if (json case {
      'version': _version,
      'categories': final List<Object?> items,
    }) {
      final usedIds = <String>{};
      // ID가 없거나 겹치면 순서 변경과 수정이 엉뚱한 항목에 적용되므로 새로 만든다.
      String uniqueId(Object? id) =>
          id is String && id.isNotEmpty && usedIds.add(id)
          ? id
          : createPhraseId();
      return [
        for (final item in items)
          if (item
              case {
                'name': final String name,
                'phrases': final List<Object?> phrases,
              }
              when name.trim().isNotEmpty)
            PhraseCategory(
              id: uniqueId(item['id']),
              name: name,
              phrases: [
                for (final phrase in phrases)
                  if (phrase case {'text': final String text}
                      when text.trim().isNotEmpty)
                    Phrase(id: uniqueId(phrase['id']), text: text),
              ],
            ),
      ];
    }
    return const [];
  }
}

/// 처음 보여 줄 문구 (G105 초기 기본 문구). 키보드의 `PhraseCategory.defaults`와 같게 둔다.
const defaultPhraseCategories = [
  PhraseCategory(
    id: 'praise',
    name: '칭찬',
    phrases: [
      Phrase(id: 'praise-1', text: '맛있게 드셔 주셔서 감사해요! 또 찾아 주세요 :)'),
      Phrase(id: 'praise-2', text: '좋은 리뷰 남겨 주셔서 힘이 나요. 감사합니다!'),
    ],
  ),
  PhraseCategory(
    id: 'complaint',
    name: '불만',
    phrases: [
      Phrase(
        id: 'complaint-1',
        text: '불편을 드려 정말 죄송합니다. 말씀해 주신 부분은 바로 확인하겠습니다.',
      ),
      Phrase(id: 'complaint-2', text: '기대에 미치지 못해 죄송합니다. 더 나은 모습으로 보답하겠습니다.'),
    ],
  ),
  PhraseCategory(
    id: 'request',
    name: '요구',
    phrases: [
      Phrase(id: 'request-1', text: '소중한 의견 감사합니다. 말씀해 주신 내용은 꼭 살펴보겠습니다.'),
      Phrase(id: 'request-2', text: '좋은 제안 고맙습니다. 반영할 수 있는지 확인해 보겠습니다.'),
    ],
  ),
  PhraseCategory(
    id: 'reorder',
    name: '재주문 감사',
    phrases: [
      Phrase(id: 'reorder-1', text: '다시 찾아 주셔서 정말 감사합니다. 늘 한결같이 준비하겠습니다.'),
      Phrase(id: 'reorder-2', text: '또 들러 주셔서 힘이 납니다. 다음에도 잘 부탁드려요 :)'),
    ],
  ),
];

final phraseRepositoryProvider = Provider<PhraseRepository>(
  (ref) => LocalPhraseRepository(PhraseStore()),
);
