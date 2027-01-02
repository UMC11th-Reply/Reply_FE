import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reply/app/reply_app.dart';
import 'package:reply/data/repositories/auth_repository.dart';
import 'package:reply/data/repositories/phrase_repository.dart';
import 'package:reply/data/services/phrase_store.dart';
import 'package:reply/domain/models/phrase_account.dart';
import 'package:reply/domain/models/phrase_category.dart';
import 'package:reply/ui/core/reply_navigation.dart';
import 'package:reply/ui/onboarding/splash_screen.dart';
import 'package:reply/ui/template/view_models/phrase_account_view_model.dart';
import 'package:reply/ui/template/view_models/phrase_categories_view_model.dart';
import 'package:reply/ui/template/view_models/phrase_category_form_view_model.dart';
import 'package:reply/ui/template/views/phrase_category_form_screen.dart';
import 'package:reply/ui/template/views/phrase_category_list_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';
// 테스트용 메모리 저장소만 쓰므로 직접 의존성으로 추가하지 않는다.
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import '../../auth_support.dart';
import '../core/widget_support.dart';
import 'phrase_test_support.dart';

/// 문구 저장이 끝나는 시점과 실패를 테스트에서 정한다. 값은 메모리 저장소에 남는다.
class _SlowStore extends PhraseStore {
  Completer<void>? readingAccount;
  Completer<void>? writing;
  Completer<void>? removing;
  bool failsToReadAccount = false;
  bool failsToWrite = false;
  bool failsToWriteAccount = false;
  bool failsToRemove = false;

  @override
  Future<String?> readAccount() async {
    await readingAccount?.future;
    if (failsToReadAccount) throw StateError('read');
    return super.readAccount();
  }

  @override
  Future<void> writeAccount(String value) async {
    if (failsToWriteAccount) throw StateError('write');
    await super.writeAccount(value);
  }

  @override
  Future<void> removeCategories(String accountId) async {
    await removing?.future;
    if (failsToRemove) throw StateError('remove');
    await super.removeCategories(accountId);
  }

  @override
  Future<void> writeCategories(String accountId, String value) async {
    await writing?.future;
    if (failsToWrite) throw StateError('write');
    await super.writeCategories(accountId, value);
  }
}

/// 로그아웃이 실패하는 시점을 테스트에서 정한다.
class _Auth extends FakeAuthRepository {
  bool failsToLogout = false;

  @override
  Future<void> logout() async {
    if (failsToLogout) throw StateError('logout');
    await super.logout();
  }
}

PhraseCategory _named(String name) => PhraseCategory(id: name, name: name);

void main() {
  setUp(
    () => SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty(),
  );
  tearDown(() => SharedPreferencesAsyncPlatform.instance = null);

  late _SlowStore store;
  late ProviderContainer container;

  PhraseAccountViewModel account() =>
      container.read(phraseAccountProvider.notifier);
  PhraseCategoriesViewModel list(String id) =>
      container.read(phraseCategoriesViewModelProvider(id).notifier);
  Future<List<String>> names(String id) async => [
    for (final item in await container.read(
      phraseCategoriesViewModelProvider(id).future,
    ))
      item.name,
  ];

  /// 앱을 다시 켠 것처럼 기기에 저장된 값만 남기고 새로 시작한다.
  Future<PhraseAccount> launch() {
    store = _SlowStore();
    container = ProviderContainer.test(
      overrides: [
        authRepositoryProvider.overrideWithValue(FakeAuthRepository()),
        phraseRepositoryProvider.overrideWithValue(
          LocalPhraseRepository(store),
        ),
      ],
    );
    return container.read(phraseAccountProvider.future);
  }

  /// 로그인해 카테고리 하나를 더한다.
  Future<void> addAs(String id, String name) async {
    await account().signIn(id);
    await names(id);
    expect(await list(id).upsert(_named(name)), isTrue);
  }

  const defaults = ['칭찬', '불만', '요구', '재주문 감사'];

  group('로그인 상태', () {
    test('처음에는 로그아웃 상태이고 관리할 계정이 없다', () async {
      final account = await launch();
      expect(account, const PhraseAccount.signedOut());
      expect(account.managedId, isNull);
    });

    test('계정마다 따로 저장하고 다시 로그인하면 그대로 보인다', () async {
      await launch();
      await addAs('가', '가의 분류');
      await account().signIn('나');
      expect(await names('나'), defaults);
      await addAs('나', '나의 분류');
      await account().signIn('가');
      expect(await names('가'), [...defaults, '가의 분류']);
      expect(await names('나'), [...defaults, '나의 분류']);
    });

    test('자동 로그인이 만료되면 직전 계정을 유지하고 관리만 막는다', () async {
      await launch();
      await addAs('가', '가의 분류');
      await account().expire();
      expect(await launch(), const PhraseAccount.expired('가'));
      expect(container.read(phraseAccountProvider).value?.managedId, isNull);
      expect(await names('가'), contains('가의 분류'));
      expect(await list('가').upsert(_named('만료 뒤')), isFalse);
      await account().signIn('가');
      expect(await names('가'), [...defaults, '가의 분류']);
    });

    test('직접 로그아웃하면 숨기고, 다시 로그인하면 되살린다', () async {
      await launch();
      await addAs('가', '가의 분류');
      await account().signOut();
      expect(await launch(), const PhraseAccount.signedOut());
      // 로그아웃한 뒤에 만료 처리가 와도 이전 계정으로 돌아가지 않는다.
      await account().expire();
      expect(await launch(), const PhraseAccount.signedOut());
      await account().signIn('가');
      expect(await names('가'), [...defaults, '가의 분류']);
    });

    test('앱을 다시 켜도 로그인한 계정과 문구가 남는다', () async {
      await launch();
      await addAs('가', '가의 분류');
      expect(await launch(), const PhraseAccount.signedIn('가'));
      expect(await names('가'), [...defaults, '가의 분류']);
    });

    test('탈퇴하면 그 계정의 문구만 지운다', () async {
      await launch();
      await addAs('나', '나의 분류');
      await addAs('가', '가의 분류');
      await account().withdraw('가');
      expect(await store.readCategories('가'), isNull);
      expect(
        container.read(phraseAccountProvider).value,
        const PhraseAccount.signedOut(),
      );
      // 같은 실행에서 다시 가입해도 지운 문구가 캐시에 남아 있지 않다.
      await account().signIn('가');
      expect(await names('가'), defaults);
      expect(await launch(), const PhraseAccount.signedIn('가'));
      expect(await names('가'), defaults);
      expect(await names('나'), [...defaults, '나의 분류']);
    });

    test('다른 계정으로 바꾼 뒤 늦게 온 탈퇴는 지금 계정을 로그아웃하지 않는다', () async {
      await launch();
      await addAs('가', '가의 분류');
      await account().signIn('나');
      await account().withdraw('가');
      expect(await store.readCategories('가'), isNull);
      expect(await launch(), const PhraseAccount.signedIn('나'));
    });
  });

  group('저장 실패', () {
    PhraseAccount? shown() => container.read(phraseAccountProvider).value;

    for (final before in const [
      PhraseAccount.signedIn('가'),
      PhraseAccount.expired('가'),
    ]) {
      final name = before.isExpired ? '만료' : '로그인';

      Future<void> prepare() async {
        await launch();
        await addAs('가', '가의 분류');
        if (before.isExpired) await account().expire();
      }

      test('$name 상태에서 로그아웃을 저장하지 못하면 되돌리고 다시 시도할 수 있다', () async {
        await prepare();
        store.failsToWriteAccount = true;
        await expectLater(account().signOut(), throwsStateError);
        expect(shown(), before);
        store.failsToWriteAccount = false;
        await account().signOut();
        expect(shown(), const PhraseAccount.signedOut());
        expect(await launch(), const PhraseAccount.signedOut());
        expect(await store.readCategories('가'), isNotNull);
      });

      test('$name 상태에서 문구를 지우지 못하면 탈퇴할 계정을 잃지 않는다', () async {
        await prepare();
        store.failsToRemove = true;
        await expectLater(account().withdraw('가'), throwsStateError);
        expect(shown(), before);
        // 앱을 다시 켜도 누구의 문구를 지워야 하는지 남아 있다.
        expect(await launch(), before);
        await account().withdraw('가');
        expect(await store.readCategories('가'), isNull);
        expect(await launch(), const PhraseAccount.signedOut());
      });

      test('$name 상태에서 탈퇴한 뒤 로그아웃을 저장하지 못하면 다시 저장한다', () async {
        await prepare();
        store.failsToWriteAccount = true;
        await expectLater(account().withdraw('가'), throwsStateError);
        expect(shown(), before);
        store.failsToWriteAccount = false;
        await account().withdraw('가');
        expect(await store.readCategories('가'), isNull);
        expect(await launch(), const PhraseAccount.signedOut());
      });
    }

    test('탈퇴 처리 중 다른 계정으로 로그인하면 실패해도 새 로그인을 지킨다', () async {
      for (final fails in [false, true]) {
        await launch();
        await addAs('가', '가의 분류$fails');
        final removing = store.removing = Completer<void>();
        store.failsToRemove = fails;
        final withdrawn = expectLater(
          account().withdraw('가'),
          fails ? throwsStateError : completes,
        );
        final signedIn = account().signIn('나');
        removing.complete();
        await withdrawn;
        await signedIn;
        expect(shown(), const PhraseAccount.signedIn('나'));
        expect(await launch(), const PhraseAccount.signedIn('나'));
      }
    });

    test('저장된 계정을 읽는 동안 한 로그아웃을 저장하지 못하면 저장된 계정으로 돌아간다', () async {
      await launch();
      await account().signIn('가');
      launch().ignore();
      store.failsToWriteAccount = true;
      await expectLater(account().signOut(), throwsStateError);
      expect(
        await container.read(phraseAccountProvider.future),
        const PhraseAccount.signedIn('가'),
      );
      store.failsToWriteAccount = false;
      await account().signOut();
      expect(await launch(), const PhraseAccount.signedOut());
    });

    test('저장된 계정을 읽지 못했어도 다시 읽히면 탈퇴를 마칠 수 있다', () async {
      await launch();
      await addAs('가', '가의 분류');
      final loading = launch();
      store.failsToReadAccount = true;
      await expectLater(loading, throwsStateError);
      await expectLater(account().withdraw('가'), throwsStateError);
      store.failsToReadAccount = false;
      await account().withdraw('가');
      expect(await store.readCategories('가'), isNull);
      expect(await launch(), const PhraseAccount.signedOut());
    });
  });

  group('비동기 순서', () {
    test('저장된 계정을 읽는 동안 온 탈퇴는 그 계정일 때만 로그아웃한다', () async {
      for (final (saved, expected) in const [
        ('가', PhraseAccount.signedOut()),
        ('나', PhraseAccount.signedIn('나')),
      ]) {
        await launch();
        await addAs('가', '가의 분류');
        await account().signIn(saved);
        final loading = launch();
        final reading = store.readingAccount = Completer<void>();
        final withdrawn = account().withdraw('가');
        reading.complete();
        await loading;
        await withdrawn;
        expect(container.read(phraseAccountProvider).value, expected);
        expect(await store.readCategories('가'), isNull);
        expect(await launch(), expected);
      }
    });

    test('탈퇴가 계정을 읽는 동안 새로 로그인하면 로그아웃하지 않는다', () async {
      await launch();
      await addAs('가', '가의 분류');
      launch().ignore();
      final reading = store.readingAccount = Completer<void>();
      final withdrawn = account().withdraw('가');
      final signedIn = account().signIn('가');
      reading.complete();
      await withdrawn;
      await signedIn;
      expect(
        container.read(phraseAccountProvider).value,
        const PhraseAccount.signedIn('가'),
      );
      expect(await store.readCategories('가'), isNull);
      expect(await launch(), const PhraseAccount.signedIn('가'));
    });

    test('저장된 계정을 읽는 동안 로그인해도 예전 계정으로 돌아가지 않는다', () async {
      await launch();
      await account().signIn('가');
      final loading = launch();
      final signedIn = account().signIn('나');
      expect(await loading, const PhraseAccount.signedIn('나'));
      await signedIn;
      await pumpEventQueue();
      expect(
        container.read(phraseAccountProvider).value,
        const PhraseAccount.signedIn('나'),
      );
      expect(await launch(), const PhraseAccount.signedIn('나'));
    });

    test('저장된 계정을 읽는 동안 만료 처리와 로그인이 겹쳐도 새 계정을 만료시키지 않는다', () async {
      await launch();
      await account().signIn('가');
      launch().ignore();
      final expired = account().expire();
      await account().signIn('나');
      await expired;
      expect(
        container.read(phraseAccountProvider).value,
        const PhraseAccount.signedIn('나'),
      );
      expect(await launch(), const PhraseAccount.signedIn('나'));
    });

    test('유효한 로그인 없이 켤 때마다 만료 처리해도 직전 상태를 지킨다', () async {
      await launch();
      await account().signIn('가');
      for (var i = 0; i < 2; i++) {
        await launch();
        await account().expire();
        expect(await launch(), const PhraseAccount.expired('가'));
      }
      await account().signOut();
      await launch();
      await account().expire();
      expect(await launch(), const PhraseAccount.signedOut());
    });

    test('계정을 바꾼 직후에는 이전 계정의 목록이 아니라 불러오는 중이다', () async {
      await launch();
      await addAs('가', '가의 분류');
      final signedIn = account().signIn('나');
      final id = container.read(phraseAccountProvider).value?.managedId;
      final shown = container.read(phraseCategoriesViewModelProvider(id!));
      expect(shown.isLoading, isTrue);
      expect(shown.value, isNull);
      await signedIn;
    });

    test('저장이 끝나기 전에 계정을 바꾸면 원래 계정에만 저장된다', () async {
      await launch();
      await account().signIn('가');
      await names('가');
      final writing = store.writing = Completer<void>();
      final saving = list('가').upsert(_named('가의 분류'));
      final signedIn = account().signIn('나');
      writing.complete();
      expect(await saving, isTrue);
      await signedIn;
      expect(await names('나'), defaults);
      expect(await store.readCategories('나'), isNull);
      expect(await launch(), const PhraseAccount.signedIn('나'));
      expect(await names('가'), [...defaults, '가의 분류']);
    });

    test('저장이 끝나기 전에 탈퇴해도 문구가 되살아나지 않는다', () async {
      await launch();
      await account().signIn('가');
      await names('가');
      final writing = store.writing = Completer<void>();
      final saving = list('가').upsert(_named('가의 분류'));
      final withdrawing = account().withdraw('가');
      writing.complete();
      await saving;
      await withdrawing;
      expect(await store.readCategories('가'), isNull);
    });

    test('저장에 실패해도 다음 작업을 막지 않고 이전 목록으로 되돌린다', () async {
      await launch();
      await account().signIn('가');
      await names('가');
      store.failsToWrite = true;
      expect(await list('가').upsert(_named('실패')), isFalse);
      expect(await names('가'), defaults);
      await account().signOut();
      expect(await launch(), const PhraseAccount.signedOut());
    });

    test('계정을 바꾼 뒤 이전 화면에서 누른 저장은 받지 않는다', () async {
      await launch();
      await account().signIn('가');
      await names('가');
      final form = phraseCategoryFormViewModelProvider((
        accountId: '가',
        categoryId: null,
      ));
      container.listen(form, (_, _) {});
      container.read(form.notifier).changeName('늦은 저장');
      await account().signIn('나');
      expect(await container.read(form.notifier).save(), isFalse);
      expect(await store.readCategories('가'), isNull);
      expect(await store.readCategories('나'), isNull);
    });
  });

  test('계정을 나누기 전에 저장한 문구는 어떤 계정에도 보이지 않고 그대로 남는다', () async {
    const key = 'phrase_categories';
    const saved =
        '{"version":1,"categories":[{"id":"x","name":"예전","phrases":[]}]}';
    final preferences = SharedPreferencesAsync();
    await preferences.setString(key, saved);
    await launch();
    await addAs('가', '가의 분류');
    expect(await names('가'), [...defaults, '가의 분류']);
    await account().signOut();
    await account().signIn('나');
    expect(await names('나'), defaults);
    await account().withdraw('나');
    await account().withdraw('가');
    expect(await preferences.getString(key), saved);
  });

  group('화면', () {
    setUpAll(loadFont);

    final listScreen = find.byType(PhraseCategoryListScreen);
    final formScreen = find.byType(PhraseCategoryFormScreen);
    final splash = find.byType(SplashScreen);

    ProviderContainer containerOf(WidgetTester tester) =>
        ProviderScope.containerOf(tester.element(find.byType(ReplyApp)));

    for (final (name, account) in [
      ('로그아웃', const PhraseAccount.signedOut()),
      ('만료', const PhraseAccount.expired(testAccountId)),
    ]) {
      for (final path in ['', '/new', '/praise']) {
        testWidgets('$name 상태로 /my/phrases$path 를 열면 온보딩으로 간다', (tester) async {
          final repository = FakePhraseRepository()..account = account;
          await openApp(tester, repository, location: '/my/phrases$path');
          expect(splash, findsOneWidget);
          expect(listScreen, findsNothing);
          expect(formScreen, findsNothing);
        });
      }

      testWidgets('$name 상태면 마이에 카테고리 개수를 보여 주지 않는다', (tester) async {
        final repository = FakePhraseRepository()..account = account;
        await openApp(tester, repository, location: '/my');
        expect(find.textContaining('개 카테고리'), findsNothing);
      });
    }

    testWidgets('적던 중에 로그인이 만료되면 저장하지 않고 화면을 닫는다', (tester) async {
      final repository = FakePhraseRepository(categoriesOf(2));
      await openApp(tester, repository);
      await tester.tap(find.text('분류1'));
      await settle(tester);
      await tester.enterText(find.byType(TextField).first, '적던 이름');
      await tester.pump();
      await tester.tap(find.byTooltip('뒤로가기'));
      await tester.pumpAndSettle();
      expect(find.text('저장하지 않고 나갈까요?'), findsOneWidget);
      unawaited(
        containerOf(tester).read(phraseAccountProvider.notifier).expire(),
      );
      await tester.pumpAndSettle();
      expect(splash, findsOneWidget);
      expect(formScreen, findsNothing);
      expect(find.text('저장하지 않고 나갈까요?'), findsNothing);
      expect(repository.saveCount, 0);
      expect(tester.takeException(), isNull);
    });

    testWidgets('화면을 연 채 계정이 바뀌면 첫 프레임부터 이전 계정의 것이 없다', (tester) async {
      final repository = FakePhraseRepository(categoriesOf(2));
      await repository.save('user-2', [_named('둘째 계정')]);
      await openApp(tester, repository);
      expect(find.text('분류1'), findsOneWidget);
      unawaited(
        containerOf(tester)
            .read(phraseAccountProvider.notifier)
            .signIn('user-2'),
      );
      await tester.pump();
      expect(find.text('분류1'), findsNothing);
      await tester.pumpAndSettle();
      expect(find.text('둘째 계정'), findsOneWidget);
    });

    late _Auth auth;
    setUp(() => auth = _Auth());

    Future<ProviderContainer> openMy(
      WidgetTester tester,
      _SlowStore store,
      PhraseAccount account,
    ) async {
      final repository = LocalPhraseRepository(store);
      await repository.saveAccount(account);
      await repository.save('12', [_named('내 분류')]);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authRepositoryProvider.overrideWithValue(auth),
            phraseRepositoryProvider.overrideWithValue(repository),
          ],
          child: const ReplyApp(initialLocation: '/my'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView), const Offset(0, -500));
      await tester.pumpAndSettle();
      return containerOf(tester);
    }

    Future<void> leave(WidgetTester tester, String button) async {
      await tester.tap(find.widgetWithText(TextButton, button));
      await tester.pumpAndSettle();
      await tester.tap(
        find
            .widgetWithText(TextButton, button == '로그아웃' ? '로그아웃' : '탈퇴하기')
            .last,
      );
      await tester.pumpAndSettle();
    }

    for (final (button, failure, message) in [
      ('로그아웃', '토큰 삭제', '로그아웃하지 못했어요. 잠시 후 다시 시도해 주세요'),
      ('회원 탈퇴', '토큰 삭제', '탈퇴를 마치지 못했어요. 잠시 후 다시 시도해 주세요'),
      ('로그아웃', '계정 상태 저장', '로그아웃하지 못했어요. 잠시 후 다시 시도해 주세요'),
      ('회원 탈퇴', '계정 상태 저장', '탈퇴를 마치지 못했어요. 잠시 후 다시 시도해 주세요'),
      ('회원 탈퇴', '문구 삭제', '탈퇴를 마치지 못했어요. 잠시 후 다시 시도해 주세요'),
    ]) {
      testWidgets('$button 중 $failure에 실패하면 알리고 머문 뒤 다시 시도할 수 있다', (
        tester,
      ) async {
        final store = _SlowStore();
        await openMy(tester, store, const PhraseAccount.signedIn('12'));
        auth.failsToLogout = failure == '토큰 삭제';
        store
          ..failsToWriteAccount = failure == '계정 상태 저장'
          ..failsToRemove = failure == '문구 삭제';
        await leave(tester, button);
        expect(splash, findsNothing);
        if (auth.failsToLogout) {
          // 로그인이 남아 있으므로 계정도 그대로다.
          expect(
            await LocalPhraseRepository(store).fetchAccount(),
            const PhraseAccount.signedIn('12'),
          );
          expect(
            await store.readCategories('12'),
            button == '로그아웃' ? isNotNull : isNull,
          );
        }
        expect(find.text(message), findsOneWidget);
        expect(
          tester.getRect(find.text(message)).bottom,
          lessThan(tester.getRect(find.byType(ReplyBottomNavigation)).top),
        );

        auth.failsToLogout = false;
        store
          ..failsToWriteAccount = false
          ..failsToRemove = false;
        // 안내가 버튼을 가리는 동안(2초)은 누를 수 없다.
        await tester.pump(const Duration(seconds: 3));
        await tester.pumpAndSettle();
        expect(find.text(message), findsNothing);
        await leave(tester, button);
        expect(splash, findsOneWidget);
        // 문구를 정리하지 못했으면 토큰은 건드리지 않는다.
        expect(auth.logouts, 1);
        expect(
          await LocalPhraseRepository(store).fetchAccount(),
          const PhraseAccount.signedOut(),
        );
        expect(
          await store.readCategories('12'),
          button == '로그아웃' ? isNotNull : isNull,
        );
      });
    }

    testWidgets('만료된 계정에서 탈퇴해도 그 계정의 문구를 지운다', (tester) async {
      final store = _SlowStore();
      await openMy(tester, store, const PhraseAccount.expired('12'));
      await leave(tester, '회원 탈퇴');
      expect(splash, findsOneWidget);
      expect(await store.readCategories('12'), isNull);
    });

    testWidgets('기기에서 다 지운 뒤에 온보딩으로 간다', (tester) async {
      final store = _SlowStore();
      await openMy(tester, store, const PhraseAccount.signedIn('12'));
      final removing = store.removing = Completer<void>();
      await leave(tester, '회원 탈퇴');
      expect(splash, findsNothing);
      removing.complete();
      await tester.pumpAndSettle();
      expect(splash, findsOneWidget);
    });

    testWidgets('탈퇴를 확인하는 사이 계정이 바뀌면 새 계정은 그대로 둔다', (tester) async {
      final store = _SlowStore();
      final container = await openMy(
        tester,
        store,
        const PhraseAccount.signedIn('12'),
      );
      await tester.tap(find.widgetWithText(TextButton, '회원 탈퇴'));
      await tester.pumpAndSettle();
      await container.read(phraseAccountProvider.notifier).signIn('34');
      await LocalPhraseRepository(store).save('34', [_named('34의 분류')]);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, '탈퇴하기'));
      await tester.pumpAndSettle();
      expect(await store.readCategories('12'), isNull);
      expect(await store.readCategories('34'), isNotNull);
      expect(
        await LocalPhraseRepository(store).fetchAccount(),
        const PhraseAccount.signedIn('34'),
      );
    });

    for (final (button, confirm, deleted) in [
      ('로그아웃', '로그아웃', false),
      ('회원 탈퇴', '탈퇴하기', true),
    ]) {
      testWidgets('$button 뒤 다시 로그인하면 문구가 ${deleted ? '초기 문구다' : '그대로다'}', (
        tester,
      ) async {
        final store = PhraseStore();
        final repository = LocalPhraseRepository(store);
        await repository.saveAccount(const PhraseAccount.signedIn('12'));
        await repository.save('12', [_named('내 분류')]);
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              authRepositoryProvider.overrideWithValue(auth),
              phraseRepositoryProvider.overrideWithValue(repository),
            ],
            child: const ReplyApp(initialLocation: '/my'),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('1개 카테고리'), findsOneWidget);
        await tester.drag(find.byType(ListView), const Offset(0, -500));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(TextButton, button));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(TextButton, confirm).last);
        await tester.pumpAndSettle();
        expect(splash, findsOneWidget);
        expect(
          await repository.fetchAccount(),
          const PhraseAccount.signedOut(),
        );
        expect(await store.readCategories('12'), deleted ? isNull : isNotNull);
        await containerOf(tester)
            .read(phraseAccountProvider.notifier)
            .signIn('12');
        expect((await repository.fetch('12')).length, deleted ? 4 : 1);
      });
    }
  });
}
