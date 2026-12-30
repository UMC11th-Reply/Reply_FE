import 'dart:math';

import 'package:flutter/widgets.dart';

/// 정책 STORE-07에서 정한 값.
const phraseCategoryMinCount = 1;
const phraseCategoryMaxCount = 8;
const phraseCategoryNameMaxLength = 10;
const phraseMaxCount = 10;
const phraseMaxLength = 100;

/// 카테고리나 문구를 새로 만들 때 쓰는 ID. 이름이나 내용이 같아도 겹치지 않는다.
String createPhraseId() => [
  DateTime.now().microsecondsSinceEpoch,
  Random().nextInt(1 << 32),
].map((value) => value.toRadixString(36)).join('-');

/// 앞뒤 공백을 빼고 1자 이상이면서 [maxLength]자를 넘지 않는지. 사람이 세는 글자 수로 센다.
bool _fits(String text, int maxLength) {
  final length = text.trim().characters.length;
  return length > 0 && length <= maxLength;
}

/// 키보드에서 한 번에 넣는 기본 문구.
@immutable
class Phrase {
  const Phrase({required this.id, required this.text});

  final String id;
  final String text;

  static bool isValidText(String text) => _fits(text, phraseMaxLength);

  @override
  bool operator ==(Object other) =>
      other is Phrase && other.id == id && other.text == text;

  @override
  int get hashCode => Object.hash(id, text);
}

/// 기본 문구 카테고리. [phrases]의 순서가 사용자가 정한 순서다.
@immutable
class PhraseCategory {
  const PhraseCategory({
    required this.id,
    required this.name,
    this.phrases = const [],
  });

  final String id;
  final String name;
  final List<Phrase> phrases;

  static bool isValidName(String name) =>
      _fits(name, phraseCategoryNameMaxLength);

  bool get isValid =>
      isValidName(name) &&
      phrases.length <= phraseMaxCount &&
      phrases.every((phrase) => Phrase.isValidText(phrase.text));
}
