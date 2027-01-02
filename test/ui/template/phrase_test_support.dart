import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reply/app/reply_app.dart';
import 'package:reply/data/repositories/member_repository.dart';
import 'package:reply/data/repositories/phrase_repository.dart';
import 'package:reply/domain/models/phrase_account.dart';
import 'package:reply/domain/models/phrase_category.dart';

const testAccountId = 'user-1';

/// 저장 시점과 실패를 테스트에서 정하는 저장소. 처음에는 [testAccountId]로 로그인해 있다.
class FakePhraseRepository implements PhraseRepository {
  FakePhraseRepository([
    List<PhraseCategory> categories = defaultPhraseCategories,
  ]) : _saved = {testAccountId: categories};

  final Map<String, List<PhraseCategory>> _saved;
  PhraseAccount account = const PhraseAccount.signedIn(testAccountId);
  bool failsToFetch = false;
  bool failsToSave = false;
  int saveCount = 0;

  /// 값이 있으면 이 작업이 끝날 때까지 저장을 미룬다.
  Future<void>? saveGate;

  List<PhraseCategory> get categories => _saved[testAccountId]!;

  @override
  Future<PhraseAccount> fetchAccount() async => account;

  @override
  Future<void> saveAccount(PhraseAccount account) async =>
      this.account = account;

  @override
  Future<List<PhraseCategory>> fetch(String accountId) async {
    if (failsToFetch) throw StateError('fetch');
    return _saved[accountId] ?? defaultPhraseCategories;
  }

  @override
  Future<void> save(String accountId, List<PhraseCategory> categories) async {
    saveCount++;
    await saveGate;
    if (failsToSave) throw StateError('save');
    _saved[accountId] = categories;
  }

  @override
  Future<void> delete(String accountId) async => _saved.remove(accountId);
}

List<PhraseCategory> categoriesOf(int count) => [
  for (var i = 1; i <= count; i++) PhraseCategory(id: 'c$i', name: '분류$i'),
];

PhraseCategory categoryWith(List<String> texts, {String name = '칭찬'}) =>
    PhraseCategory(
      id: 'c1',
      name: name,
      phrases: [
        for (final (index, text) in texts.indexed)
          Phrase(id: 'p${index + 1}', text: text),
      ],
    );

/// 피그마와 같은 390×844 화면으로 앱을 연다.
Future<void> openApp(
  WidgetTester tester,
  FakePhraseRepository repository, {
  String location = '/my/phrases',
  Size size = const Size(390, 844),
  double textScale = 1,
  EdgeInsets safeArea = const EdgeInsets.only(top: 47, bottom: 34),
}) async {
  final padding = FakeViewPadding(top: safeArea.top, bottom: safeArea.bottom);
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = size
    ..padding = padding
    ..viewPadding = padding;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [phraseRepositoryProvider.overrideWithValue(repository)],
      child: ReplyApp(initialLocation: location),
    ),
  );
  await tester.pumpAndSettle();
}

/// 시스템 키보드가 올라온 상태로 바꾼다.
Future<void> showKeyboard(WidgetTester tester, {double height = 336}) async {
  tester.view
    ..viewInsets = FakeViewPadding(bottom: height)
    ..padding = const FakeViewPadding(top: 47);
  await tester.pumpAndSettle();
}

/// 두 번 누르기를 막는 시간이 지나게 한다.
Future<void> settle(WidgetTester tester) async {
  await tester.pumpAndSettle();
  await tester.pump(const Duration(milliseconds: 400));
}

class FakeMemberRepository implements MemberRepository {
  const FakeMemberRepository();

  @override
  Future<String> fetchMyId() async => '1';
}
