import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:reply/app/reply_app.dart';
import 'package:reply/data/repositories/auth_repository.dart';
import 'package:reply/data/repositories/member_repository.dart';
import 'package:reply/data/repositories/phrase_repository.dart';
import 'package:reply/data/services/phrase_store.dart';
import 'package:reply/domain/models/phrase_account.dart';
import 'package:reply/domain/models/phrase_category.dart';
import 'package:reply/ui/home/home_screen.dart';
import 'package:reply/ui/my/my_screen.dart';
import 'package:reply/ui/onboarding/login_screen.dart';
import 'package:reply/ui/onboarding/splash_screen.dart';
import 'package:reply/ui/template/view_models/phrase_account_view_model.dart';
import 'package:reply/ui/template/view_models/phrase_categories_view_model.dart';
import 'package:reply/ui/template/views/phrase_category_list_screen.dart';

import '../../auth_support.dart';

/// 앱을 껐다 켜도 남는 것. [stepsLeft]만큼 쓰고 나면 그 뒤로는 모두 실패해, 그 순간
/// 앱이 꺼진 것과 같아진다.
class _Device {
  String? token;
  String? account;
  final categories = <String, String>{};
  int stepsLeft = 1000;

  void write(void Function() change) {
    if (stepsLeft-- <= 0) throw StateError('stopped');
    change();
  }
}

/// 토큰 대신 그 주인의 회원 번호를 기기에 남기는 가짜 로그인.
class _Auth extends FakeAuthRepository {
  _Auth(this.device);

  final _Device device;

  /// 다음에 로그인할 회원.
  String member = '1';

  Completer<void>? leaving;

  @override
  Future<bool> hasSession() async => device.token != null;

  @override
  Future<void> start(LoginResult login) async {
    device.write(() => device.token = member);
    await super.start(login);
  }

  @override
  Future<String> accessToken({String? rejected}) async {
    if (device.token == null) throw const SignedOutException();
    return 'access';
  }

  @override
  Future<void> logout() async {
    await leaving?.future;
    device.write(() => device.token = null);
    await super.logout();
  }

  void expire() {
    device.token = null;
    onExpired!();
  }
}

/// 토큰의 주인을 알려 주는 서버.
class _Members implements MemberRepository {
  _Members(this.auth);

  final _Auth auth;

  /// 거짓이면 내 정보 조회에 실패한다.
  bool answers = true;

  /// 새 토큰도 거절해 로그인이 만료된다.
  bool rejects = false;

  /// 재발급은 되지만 내 정보 조회만 거절해, 만료를 따로 알리지 않는다.
  bool refuses = false;
  Completer<void>? answering;

  @override
  Future<String> fetchMyId() async {
    await auth.accessToken();
    if (rejects) {
      auth.expire();
      throw const SignedOutException();
    }
    final refused = refuses;
    final owner = auth.device.token!;
    await answering?.future;
    if (refused) throw const SignedOutException();
    if (!answers) throw StateError('offline');
    return owner;
  }
}

class _Store extends PhraseStore {
  _Store(this.device);

  final _Device device;

  @override
  Future<String?> readAccount() async => device.account;

  @override
  Future<void> writeAccount(String value) async =>
      device.write(() => device.account = value);

  @override
  Future<String?> readCategories(String accountId) async =>
      device.categories[accountId];

  @override
  Future<void> writeCategories(String accountId, String value) async =>
      device.write(() => device.categories[accountId] = value);

  @override
  Future<void> removeCategories(String accountId) async =>
      device.write(() => device.categories.remove(accountId));
}

void main() {
  const defaults = ['칭찬', '불만', '요구', '재주문 감사'];
  const signedOut = PhraseAccount.signedOut();
  const unknown = PhraseAccount.unknown();
  final login = loginResult(isNew: false, agreed: true);

  late _Device device;
  late _Auth auth;
  late _Members members;
  late ProviderContainer container;
  setUp(() => device = _Device());

  PhraseAccountViewModel account() =>
      container.read(phraseAccountProvider.notifier);
  PhraseAccount? shown() => container.read(phraseAccountProvider).value;

  /// 앱을 켠다. [main]과 같은 순서로 저장된 로그인과 문구 계정을 맞춘다.
  Future<void> launch({bool answers = true}) async {
    device.stepsLeft = 1000;
    auth = _Auth(device)..result = login;
    members = _Members(auth)..answers = answers;
    container = ProviderContainer.test(
      overrides: [
        authRepositoryProvider.overrideWithValue(auth),
        memberRepositoryProvider.overrideWithValue(members),
        phraseRepositoryProvider.overrideWithValue(
          LocalPhraseRepository(_Store(device)),
        ),
      ],
    );
    await account().restore(signedIn: await auth.hasSession());
  }

  Future<List<String>> names() async => [
    for (final item in await container.read(
      phraseCategoriesViewModelProvider(shown()!.id!).future,
    ))
      item.name,
  ];

  Future<void> logInAs(String member) {
    auth.member = member;
    return account().logIn(login);
  }

  /// 로그인해 그 회원의 이름을 단 분류를 더한다.
  Future<void> addAs(String member) async {
    await logInAs(member);
    await names();
    final list = phraseCategoriesViewModelProvider(member).notifier;
    await container
        .read(list)
        .upsert(PhraseCategory(id: 'of$member', name: '$member의 분류'));
  }

  group('로그인과 문구 계정', () {
    test('새 회원은 초기 문구로 시작하고, 기존 회원은 저장한 문구를 되찾는다', () async {
      await launch();
      await logInAs('1');
      expect(shown(), const PhraseAccount.signedIn('1'));
      expect(await names(), defaults);
      await addAs('1');
      await account().signOut();
      expect(shown(), signedOut);
      await logInAs('2');
      expect(await names(), defaults);
      await account().signOut();
      await logInAs('1');
      expect(await names(), [...defaults, '1의 분류']);
    });

    test('로그인한 채 다시 켜면 그 회원의 문구가 바로 보이고, 토큰을 재발급해도 그대로다', () async {
      await launch();
      await addAs('1');
      await launch();
      expect(shown(), const PhraseAccount.signedIn('1'));
      await account().identify();
      expect(shown(), const PhraseAccount.signedIn('1'));
      expect(await names(), [...defaults, '1의 분류']);
    });

    test('로그인이 만료되면 직전 회원의 문구를 남기고, 다른 회원이 로그인하면 숨긴다', () async {
      await launch();
      await addAs('1');
      device.token = null;
      await launch();
      expect(shown(), const PhraseAccount.expired('1'));
      expect(await names(), contains('1의 분류'));
      final changes = <PhraseAccount?>[];
      container.listen(
        phraseAccountProvider,
        (_, next) => changes.add(next.value),
      );
      await logInAs('2');
      expect(changes, [unknown, const PhraseAccount.signedIn('2')]);
      expect(await names(), defaults);
    });

    test('회원 번호를 받지 못하면 직전 회원의 문구를 보여 주지 않고 보존한다', () async {
      await launch();
      await addAs('1');
      device.token = null;
      await launch(answers: false);
      await logInAs('2');
      expect(device.token, '2');
      expect(shown(), unknown);
      await launch(answers: false);
      await expectLater(account().identify(), throwsStateError);
      expect(shown(), unknown);
      expect(device.categories.keys, ['1']);
      // 다시 로그인하지 않아도 찾는다.
      members.answers = true;
      await account().identify();
      expect(shown(), const PhraseAccount.signedIn('2'));
    });

    test('토큰을 잠깐 읽지 못해 만료로 봤어도 다음에 켜면 되돌아온다', () async {
      await launch();
      await logInAs('1');
      await launch();
      await account().restore(signedIn: false);
      expect(shown(), const PhraseAccount.expired('1'));
      await launch();
      expect(shown(), const PhraseAccount.signedIn('1'));
    });

    test('확인한 회원이 저장된 계정과 다르면 확인한 회원을 따른다', () async {
      await launch();
      await addAs('1');
      device.token = '2';
      await launch();
      await account().identify();
      expect(shown(), const PhraseAccount.signedIn('2'));
      expect(await names(), defaults);
    });
  });

  test('로그인 직후 새 토큰까지 거절되면 로그인하지 않은 상태로 되돌린다', () async {
    await launch();
    await addAs('1');
    device.token = null;
    await launch();
    auth.onExpired = () => account().expire().ignore();
    members.rejects = true;
    await expectLater(logInAs('2'), throwsA(isA<SignedOutException>()));
    expect(device.token, isNull);
    expect(shown(), const PhraseAccount.expired('1'));
    members.rejects = false;
    await logInAs('2');
    expect(shown(), const PhraseAccount.signedIn('2'));
  });

  test('만료 알림 없이 회원 조회만 거절돼도 토큰을 지우고 로그인에 실패한다', () async {
    await launch();
    members.refuses = true;
    await expectLater(logInAs('2'), throwsA(isA<SignedOutException>()));
    expect(device.token, isNull);
    expect(shown(), signedOut);
  });

  test('로그인한 채 회원 조회가 거절되면 토큰을 지우고 만료된 상태로 바꾼다', () async {
    await launch();
    await addAs('1');
    await launch();
    members.refuses = true;
    await expectLater(account().identify(), throwsA(isA<SignedOutException>()));
    expect(device.token, isNull);
    expect(shown(), const PhraseAccount.expired('1'));
    expect(device.categories, contains('1'));
  });

  test('늦게 도착한 거절은 새로 로그인한 회원을 로그아웃시키지 않는다', () async {
    await launch();
    await addAs('1');
    await launch();
    members.refuses = true;
    final answering = members.answering = Completer<void>();
    final identifying = account().identify();
    await pumpEventQueue();
    members
      ..refuses = false
      ..answering = null;
    await account().signOut();
    await logInAs('2');
    answering.complete();
    await expectLater(identifying, throwsA(isA<SignedOutException>()));
    expect(device.token, '2');
    expect(shown(), const PhraseAccount.signedIn('2'));
  });

  test('로그인하며 회원을 확인하는 동안에는 직전 회원의 문구를 숨긴다', () async {
    await launch();
    await addAs('1');
    device.token = null;
    await launch();
    final answering = members.answering = Completer<void>();
    final signingIn = logInAs('2');
    await pumpEventQueue();
    expect(device.token, '2');
    expect(shown(), unknown);
    answering.complete();
    await signingIn;
    expect(shown(), const PhraseAccount.signedIn('2'));
  });

  group('도중에 멈춰도 다른 회원의 문구가 보이지 않는다', () {
    final actions = <String, Future<void> Function()>{
      '다른 회원 로그인': () => logInAs('2'),
      '같은 회원 로그인': () => logInAs('1'),
      '로그아웃': () => account().signOut(),
      '탈퇴': () => account().withdraw('1'),
    };
    for (final MapEntry(key: name, value: act) in actions.entries) {
      final leaves = name == '로그아웃' || name == '탈퇴';
      for (var steps = 0; steps < 4; steps++) {
        test('$name, $steps번 저장한 뒤', () async {
          await launch();
          await addAs('1');
          if (!leaves) {
            device.token = null;
            await launch();
          }
          device.stepsLeft = steps;
          var failed = false;
          try {
            await act();
          } catch (_) {
            failed = true;
          }
          void check() {
            final id = shown()?.id;
            if (device.token case final owner?) {
              expect(id, anyOf(isNull, owner));
            } else if (leaves) {
              expect(id, isNull);
            } else {
              // 로그인하지 못했으면 만료된 직전 회원이거나 숨긴 상태다.
              expect(shown()?.managedId, isNull);
              expect(id, anyOf(isNull, '1'));
            }
          }

          if (!failed) check();
          final token = device.token;
          await launch();
          check();
          expect(device.token, token);
          if (name != '탈퇴') expect(device.categories.keys, contains('1'));

          // 다시 시도하면 끝까지 된다.
          if (failed) {
            if (leaves && shown()?.id == null) return;
            await act();
          }
          expect(shown(), switch (name) {
            '다른 회원 로그인' => const PhraseAccount.signedIn('2'),
            '같은 회원 로그인' => const PhraseAccount.signedIn('1'),
            _ => signedOut,
          });
          expect(device.categories.containsKey('1'), name != '탈퇴');
        });
      }
    }

    for (final (name, steps) in [('문구 계정', 0), ('토큰', 1), ('회원 번호', 2)]) {
      test('로그인 중 $name 저장에 한 번 실패하면 로그인하지 않은 상태로 되돌린다', () async {
        await launch();
        await addAs('1');
        device.token = null;
        await launch();
        final flaky = _FailsOnce(device, steps);
        auth = flaky.auth..member = '2';
        container = flaky.container;
        await account().restore(signedIn: false);
        flaky.armed = true;
        await expectLater(account().logIn(login), throwsStateError);
        expect(device.token, isNull);
        expect(shown(), const PhraseAccount.expired('1'));
        await account().logIn(login);
        expect(device.token, '2');
        expect(shown(), const PhraseAccount.signedIn('2'));
      });
    }
  });

  group('겹친 요청', () {
    test('로그아웃하는 중에 온 탈퇴도 그 회원의 문구를 지운다', () async {
      await launch();
      await addAs('1');
      final leaving = auth.leaving = Completer<void>();
      final signingOut = account().signOut();
      final withdrawing = account().withdraw('1');
      leaving.complete();
      await Future.wait([signingOut, withdrawing]);
      expect(device.categories, isEmpty);
      expect(shown(), signedOut);
    });

    test('로그아웃이 끝나기 전에 로그인해도 새 토큰과 계정이 남는다', () async {
      await launch();
      await addAs('1');
      final leaving = auth.leaving = Completer<void>();
      final signingOut = account().signOut();
      final signingIn = logInAs('2');
      await pumpEventQueue();
      expect(device.token, '1');
      leaving.complete();
      await Future.wait([signingOut, signingIn]);
      expect(device.token, '2');
      expect(shown(), const PhraseAccount.signedIn('2'));
    });

    test('로그아웃하는 중에 회원을 확인해도 숨긴 계정이 돌아오지 않는다', () async {
      await launch();
      await addAs('1');
      await account().identify();
      final leaving = auth.leaving = Completer<void>();
      final signingOut = account().signOut();
      await pumpEventQueue();
      await account().identify();
      expect(shown(), unknown);
      leaving.complete();
      await signingOut;
      await launch();
      expect(shown(), signedOut);
    });

    test('회원을 확인하는 동안 로그아웃하면 늦은 결과를 버린다', () async {
      await launch();
      await addAs('1');
      await launch();
      final answering = members.answering = Completer<void>();
      final identifying = account().identify();
      await pumpEventQueue();
      members.answering = null;
      await account().signOut();
      await logInAs('2');
      answering.complete();
      await identifying;
      expect(shown(), const PhraseAccount.signedIn('2'));
    });

    test('로그아웃하는 중에 만료되고 로그아웃에도 실패하면 만료된 상태로 남는다', () async {
      await launch();
      await addAs('1');
      final leaving = auth.leaving = Completer<void>();
      final signingOut = expectLater(account().signOut(), throwsStateError);
      await pumpEventQueue();
      await account().expire();
      expect(shown(), unknown);
      leaving.completeError(StateError('logout'));
      await signingOut;
      expect(shown(), const PhraseAccount.expired('1'));
    });
  });

  group('화면', () {
    /// 홈 화면의 타이머가 남지 않게 끝나면 앱의 상태까지 정리한다.
    void screenTest(String name, Future<void> Function(WidgetTester) body) =>
        testWidgets(name, (tester) async {
          await body(tester);
          await tester.pumpWidget(const SizedBox());
          container.dispose();
        });

    Future<void> open(
      WidgetTester tester,
      String location, {
      bool answers = true,
    }) async {
      await launch(answers: answers);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          key: UniqueKey(),
          container: container,
          child: ReplyApp(initialLocation: location),
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<void> tap(WidgetTester tester, Finder finder) async {
      await tester.tap(finder);
      await tester.pumpAndSettle();
    }

    Future<void> go(WidgetTester tester, String location) async {
      GoRouter.of(tester.element(find.byType(Scaffold).first)).go(location);
      await tester.pumpAndSettle();
    }

    Future<void> leave(WidgetTester tester, String entry, String button) async {
      await go(tester, '/my');
      await tester.drag(find.byType(ListView), const Offset(0, -500));
      await tester.pumpAndSettle();
      await tap(tester, find.widgetWithText(TextButton, entry));
      await tap(tester, find.widgetWithText(TextButton, button).last);
    }

    final splash = find.byType(SplashScreen);
    final list = find.byType(PhraseCategoryListScreen);
    final failed = find.text('기본 문구를 불러오지 못했어요');
    final kakao = find.text('카카오로 계속하기');
    final apple = find.text('Apple로 계속하기');

    screenTest('카카오 계정 A의 문구가 Apple 계정 B에 보이지 않는다', (tester) async {
      await open(tester, '/onboarding/welcome-back');
      await tap(tester, kakao);
      await addAs('1');
      await go(tester, '/my/phrases');
      expect(find.text('1의 분류'), findsOneWidget);

      await leave(tester, '로그아웃', '로그아웃');
      expect(splash, findsOneWidget);
      await go(tester, '/onboarding/welcome-back');
      auth.member = '2';
      await tap(tester, apple);
      await go(tester, '/my/phrases');
      expect(find.text('1의 분류'), findsNothing);
      expect(find.text('재주문 감사'), findsOneWidget);
    });

    screenTest('로그인한 채 문구 계정을 모르면 온보딩으로 보내지 않고, 확인되면 문구를 보여 준다', (
      tester,
    ) async {
      device.token = '1';
      await open(tester, '/');
      await go(tester, '/my/phrases');
      expect(splash, findsNothing);
      expect(list, findsNothing);
      expect(failed, findsOneWidget);
      await tap(tester, find.text('다시 시도'));
      expect(list, findsOneWidget);
      expect(find.text('재주문 감사'), findsOneWidget);
    });

    screenTest('회원 번호를 받지 못해도 로그인은 되고 직전 회원의 문구는 안 보인다', (tester) async {
      await launch();
      await addAs('1');
      device.token = null;
      await open(tester, '/onboarding/welcome-back', answers: false);
      await tap(tester, kakao);
      expect(find.byType(HomeScreen), findsOneWidget);
      await go(tester, '/my');
      expect(find.textContaining('개 카테고리'), findsNothing);
      await go(tester, '/my/phrases');
      await tap(tester, find.text('다시 시도'));
      expect(failed, findsOneWidget);
      expect(splash, findsNothing);
      await tap(tester, find.byTooltip('뒤로가기'));
      expect(find.byType(MyScreen), findsOneWidget);
    });

    screenTest('문구 계정을 저장하지 못하면 로그인하지 못했다고 알리고 다시 시도할 수 있다', (tester) async {
      await open(tester, '/onboarding/welcome-back');
      device.stepsLeft = 0;
      await tap(tester, kakao);
      expect(find.byType(LoginScreen), findsOneWidget);
      expect(find.text('로그인하지 못했어요. 다시 시도해 주세요.'), findsOneWidget);
      expect(device.token, isNull);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      device.stepsLeft = 1000;
      await tap(tester, kakao);
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(shown(), const PhraseAccount.signedIn('1'));
    });

    screenTest('로그인을 취소하거나 약관을 닫으면 직전 회원의 상태를 바꾸지 않는다', (tester) async {
      await launch();
      await addAs('1');
      device.token = null;
      await open(tester, '/onboarding/welcome-back');
      final saved = device.account;
      auth.result = null;
      await tap(tester, kakao);
      auth.result = loginResult(isNew: true, agreed: false);
      await tap(tester, kakao);
      expect(find.text('동의하고 시작하기'), findsOneWidget);
      expect(shown(), const PhraseAccount.expired('1'));
      await tester.tapAt(const Offset(195, 20));
      await tester.pumpAndSettle();
      expect(shown(), const PhraseAccount.expired('1'));
      expect(device.account, saved);
      expect(device.token, isNull);
    });

    screenTest('문구 관리 중 로그인이 만료되면 온보딩으로 가고 직전 회원의 문구를 남긴다', (tester) async {
      await launch();
      await addAs('1');
      await open(tester, '/my/phrases');
      expect(find.text('1의 분류'), findsOneWidget);
      auth.expire();
      await tester.pumpAndSettle();
      expect(splash, findsOneWidget);
      expect(shown(), const PhraseAccount.expired('1'));
      await launch();
      expect(shown(), const PhraseAccount.expired('1'));
    });

    screenTest('회원을 모르는 채 탈퇴하면 확인한 뒤 그 회원의 문구를 지운다', (tester) async {
      await launch();
      await addAs('1');
      await account().signOut();
      members.answers = false;
      await logInAs('1');
      expect(shown(), unknown);
      await open(tester, '/', answers: false);
      await leave(tester, '회원 탈퇴', '탈퇴하기');
      expect(find.text('탈퇴를 마치지 못했어요. 잠시 후 다시 시도해 주세요'), findsOneWidget);
      expect(device.token, '1');
      expect(device.categories, contains('1'));
      await tester.pumpAndSettle(const Duration(seconds: 5));

      members.answers = true;
      await leave(tester, '회원 탈퇴', '탈퇴하기');
      await tester.pumpAndSettle();
      expect(device.token, isNull);
      expect(device.categories, isNot(contains('1')));
      expect(shown(), signedOut);
      expect(splash, findsOneWidget);
    });

    screenTest('탈퇴할 회원을 확인하는 동안 다른 회원이 로그인하면 그 회원의 문구를 지우지 않는다', (
      tester,
    ) async {
      await launch();
      await addAs('2');
      await account().signOut();
      members.answers = false;
      await logInAs('1');
      await open(tester, '/');
      final answering = members.answering = Completer<void>();
      await leave(tester, '회원 탈퇴', '탈퇴하기');
      members.answering = null;
      await account().signOut();
      await logInAs('2');
      answering.complete();
      await tester.pumpAndSettle();
      expect(device.token, '2');
      expect(device.categories, contains('2'));
      expect(shown(), const PhraseAccount.signedIn('2'));
    });

    screenTest('회원을 다시 확인하다 거절되면 온보딩으로 간다', (tester) async {
      device.token = '1';
      await open(tester, '/');
      await go(tester, '/my/phrases');
      members.refuses = true;
      await tap(tester, find.text('다시 시도'));
      expect(device.token, isNull);
      expect(shown(), signedOut);
      expect(splash, findsOneWidget);
    });

    screenTest('만료된 상태를 저장하지 못해도 거절된 로그인은 끝내고 온보딩으로 간다', (tester) async {
      await launch();
      await addAs('1');
      await open(tester, '/');
      members.refuses = true;
      // 토큰만 지우고 그 뒤로는 저장하지 못한다.
      device.stepsLeft = 1;
      await expectLater(
        account().identify(),
        throwsA(isA<SignedOutException>()),
      );
      await tester.pumpAndSettle();
      expect(device.token, isNull);
      expect(shown(), const PhraseAccount.expired('1'));
      expect(splash, findsOneWidget);
    });

    screenTest('로그아웃하는 중에는 탈퇴를 받지 않는다', (tester) async {
      await launch();
      await addAs('1');
      await open(tester, '/');
      final leaving = auth.leaving = Completer<void>();
      await leave(tester, '로그아웃', '로그아웃');
      await tap(tester, find.widgetWithText(TextButton, '회원 탈퇴'));
      expect(find.text('정말 탈퇴할까요?'), findsNothing);
      leaving.complete();
      await tester.pumpAndSettle();
      expect(splash, findsOneWidget);
    });

    screenTest('로그아웃이 끝나기 전에 로그인 화면으로 갔으면 첫 화면으로 돌려보내지 않는다', (tester) async {
      await launch();
      await addAs('1');
      await open(tester, '/');
      final leaving = auth.leaving = Completer<void>();
      await leave(tester, '로그아웃', '로그아웃');
      await go(tester, '/onboarding/welcome-back');
      leaving.complete();
      await tester.pumpAndSettle();
      expect(shown(), signedOut);
      expect(find.byType(LoginScreen), findsOneWidget);
    });

    screenTest('탈퇴가 끝나기 전에 다시 로그인하면 온보딩으로 돌려보내지 않는다', (tester) async {
      await launch();
      await addAs('1');
      await open(tester, '/');
      final leaving = auth.leaving = Completer<void>();
      await leave(tester, '회원 탈퇴', '탈퇴하기');
      expect(splash, findsNothing);
      await go(tester, '/onboarding/welcome-back');
      auth.member = '2';
      // 앞선 탈퇴를 기다리는 동안 로그인 버튼은 잠겨 있다.
      await tap(tester, kakao);
      expect(find.byType(LoginScreen), findsOneWidget);
      leaving.complete();
      await tester.pumpAndSettle();
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(splash, findsNothing);
      expect(device.token, '2');
      expect(device.categories, isEmpty);
      expect(shown(), const PhraseAccount.signedIn('2'));
    });
  });
}

/// [skip]번 저장한 다음 한 번만 실패하는 기기.
class _FailsOnce {
  _FailsOnce(_Device device, this.skip) {
    auth = _FlakyAuth(device, this);
    container = ProviderContainer.test(
      overrides: [
        authRepositoryProvider.overrideWithValue(auth),
        memberRepositoryProvider.overrideWithValue(_Members(auth)),
        phraseRepositoryProvider.overrideWithValue(
          LocalPhraseRepository(_FlakyStore(device, this)),
        ),
      ],
    );
  }

  int skip;
  bool armed = false;
  late final _Auth auth;
  late final ProviderContainer container;

  void step() {
    if (armed && skip-- == 0) {
      armed = false;
      throw StateError('once');
    }
  }
}

class _FlakyAuth extends _Auth {
  _FlakyAuth(super.device, this._flaky);

  final _FailsOnce _flaky;

  @override
  Future<void> start(LoginResult login) async {
    _flaky.step();
    await super.start(login);
  }
}

class _FlakyStore extends _Store {
  _FlakyStore(super.device, this._flaky);

  final _FailsOnce _flaky;

  @override
  Future<void> writeAccount(String value) async {
    _flaky.step();
    await super.writeAccount(value);
  }
}
