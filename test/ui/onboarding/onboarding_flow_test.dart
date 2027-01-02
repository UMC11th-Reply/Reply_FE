import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reply/app/reply_app.dart';
import 'package:reply/data/repositories/auth_repository.dart';
import 'package:reply/data/repositories/member_repository.dart';
import 'package:reply/data/repositories/phrase_repository.dart';
import 'package:reply/data/services/keyboard_service.dart';
import 'package:reply/data/services/social_login_service.dart';
import 'package:reply/domain/models/monthly_report.dart';
import 'package:reply/ui/core/reply_feedback.dart';
import 'package:reply/ui/home/home_screen.dart';
import 'package:reply/ui/onboarding/keyboard_guide_screen.dart';
import 'package:reply/ui/onboarding/keyboard_switch_screen.dart';
import 'package:reply/ui/onboarding/login_screen.dart';
import 'package:reply/ui/onboarding/splash_screen.dart';
import 'package:reply/ui/onboarding/views/onboarding_store_screen.dart';
import 'package:reply/ui/report/view_models/report_view_model.dart';
import 'package:reply/ui/settings/legal_document_screen.dart';
import 'package:reply/ui/settings/settings_screen.dart';

import '../../auth_support.dart';
import '../../mock_repositories.dart';
import '../core/widget_support.dart';
import '../template/phrase_test_support.dart';

void main() {
  setUpAll(loadFont);

  var enabled = false;
  String? resume;
  final calls = <String>[];
  late FakeAuthRepository auth;

  setUp(() {
    enabled = false;
    resume = null;
    calls.clear();
    auth = FakeAuthRepository();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(KeyboardService.channel, (call) async {
          calls.add(call.method);
          switch (call.method) {
            case 'isReplyEnabled':
              return enabled;
            case 'openSettings':
              resume = call.arguments as String;
            case 'takeResumeLocation':
              final location = resume;
              resume = null;
              return location;
          }
          return null;
        });
  });

  Future<void> open(
    WidgetTester tester,
    String location, {
    Size size = const Size(390, 844),
    double textScale = 1,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authRepositoryProvider.overrideWithValue(auth),
          memberRepositoryProvider.overrideWithValue(
            const FakeMemberRepository(),
          ),
          phraseRepositoryProvider.overrideWithValue(FakePhraseRepository()),
          ...mockStoreData(),
        ],
        child: ReplyApp(initialLocation: location),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String label) async {
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
  }

  Future<void> returnFromSettings(WidgetTester tester) async {
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pumpAndSettle();
  }

  /// 네이티브가 보내는 키보드 알림을 흉내 낸다.
  Future<void> keyboard(WidgetTester tester, String event, bool isReply) async {
    await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      KeyboardService.channel.name,
      const StandardMethodCodec().encodeMethodCall(MethodCall(event, isReply)),
      (_) {},
    );
    await tester.pumpAndSettle();
  }

  VoidCallback? startButton(WidgetTester tester) => tester
      .widget<TextButton>(find.widgetWithText(TextButton, '동의하고 시작하기'))
      .onPressed;

  testWidgets('키보드를 켜고 전환한 뒤 로그인해 가게 정보를 입력한다', (tester) async {
    await open(tester, '/onboarding');
    await tester.pump(const Duration(seconds: 7));
    await tester.pumpAndSettle();
    await tap(tester, '시작하기');
    await tap(tester, '다음');
    await tap(tester, '다음');
    await tap(tester, '설정 열기');
    expect(calls, ['openSettings']);

    enabled = true;
    await returnFromSettings(tester);
    expect(find.byType(KeyboardSwitchScreen), findsOneWidget);
    expect(resume, isNull);

    await tester.tap(find.byType(TextField));
    await tester.pumpAndSettle();
    await keyboard(tester, 'keyboardShown', false);
    expect(find.text('조금 더 길게 눌러 주세요'), findsNothing);
    await keyboard(tester, 'keyboardChanged', false);
    expect(find.text('조금 더 길게 눌러 주세요'), findsOneWidget);
    await keyboard(tester, 'keyboardChanged', true);
    expect(find.text('모든 준비가 끝났어요!'), findsNothing);
    await tap(tester, '다음');
    expect(find.text('모든 준비가 끝났어요!'), findsOneWidget);
    await tap(tester, '로그인하고 시작하기');
    expect(find.text('완료'), findsNWidgets(2));

    await tap(tester, '카카오로 계속하기');
    await tap(tester, '전체 동의');
    await tap(tester, '동의하고 시작하기');
    expect(find.byType(OnboardingStoreScreen), findsOneWidget);

    await tester.enterText(find.byType(TextField), '새 가게');
    await tester.pump();
    await tap(tester, '숙박');
    await tap(tester, '저장하고 시작하기');
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.textContaining('새 가게'), findsWidgets);
  });

  testWidgets('Reply 키보드면 지구본 안내를 숨기고, 다른 키보드로 바꾸면 다시 보인다', (tester) async {
    const tip = '지구본을 길게 눌러 Reply를 골라 주세요';
    await open(tester, '/onboarding/keyboard/switch');
    await tester.tap(find.byType(TextField));
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pumpAndSettle();
    expect(find.text(tip), findsOneWidget);
    // 입력칸을 누르면 두 알림이 모두 올 수 있다.
    await keyboard(tester, 'keyboardChanged', true);
    await keyboard(tester, 'keyboardShown', true);
    expect(find.text(tip), findsNothing);

    await keyboard(tester, 'keyboardChanged', false);
    expect(find.text('조금 더 길게 눌러 주세요'), findsNothing);
    expect(find.text(tip), findsOneWidget);
    await keyboard(tester, 'keyboardChanged', false);
    expect(find.text('조금 더 길게 눌러 주세요'), findsOneWidget);
  });

  testWidgets('키보드를 바꾸지 않아도 다음으로 로그인까지 갈 수 있다', (tester) async {
    await open(tester, '/onboarding/keyboard/switch');
    expect(find.text('건너뛰기'), findsNothing);
    await tap(tester, '다음');
    await tap(tester, '로그인하고 시작하기');
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.text('완료'), findsOneWidget);
  });

  testWidgets('키보드 안내는 한 장씩 뒤로 가고 2장에서도 건너뛸 수 있다', (tester) async {
    await open(tester, '/onboarding');
    await tester.pump(const Duration(seconds: 7));
    await tester.pumpAndSettle();
    await tap(tester, '시작하기');
    await tap(tester, '다음');
    await tap(tester, '다음');
    expect(find.text('설정 열기'), findsOneWidget);
    Future<void> back() async {
      await tester.tap(find.byTooltip('뒤로가기'));
      await tester.pumpAndSettle();
    }

    await back();
    expect(find.textContaining('스위치 두 개를'), findsOneWidget);
    await back();
    expect(find.textContaining("설정에서 '키보드'를"), findsOneWidget);
    await back();
    expect(find.byType(SplashScreen), findsOneWidget);

    await tap(tester, '시작하기');
    await tap(tester, '다음');
    await tap(tester, '건너뛰기');
    expect(find.byType(LoginScreen), findsOneWidget);
  });

  testWidgets('처음 로그인한 뒤 가게 정보 입력을 건너뛰면 홈으로 간다', (tester) async {
    await open(tester, '/onboarding/login');
    await tap(tester, 'Apple로 계속하기');
    await tap(tester, '전체 동의');
    await tap(tester, '동의하고 시작하기');
    expect(find.byType(OnboardingStoreScreen), findsOneWidget);
    await tap(tester, '건너뛰기');
    expect(find.byType(HomeScreen), findsOneWidget);
  });

  testWidgets('기존 회원은 로그인하면 바로 홈으로 간다', (tester) async {
    auth.result = loginResult(isNew: false, agreed: true);
    await open(tester, '/onboarding/welcome-back');
    await tap(tester, '카카오로 계속하기');
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(auth.requested, [SocialProvider.kakao]);
    expect(auth.started, hasLength(1));
  });

  testWidgets('약관을 닫으면 로그인하지 않고, 다시 로그인하면 가입 흐름을 이어간다', (tester) async {
    await open(tester, '/onboarding/login');
    await tap(tester, 'Apple로 계속하기');
    await tester.tapAt(const Offset(195, 20));
    await tester.pumpAndSettle();
    expect(auth.started, isEmpty);
    expect(find.byType(LoginScreen), findsOneWidget);

    auth.result = loginResult(isNew: false, agreed: false);
    await tap(tester, 'Apple로 계속하기');
    await tap(tester, '전체 동의');
    await tap(tester, '동의하고 시작하기');
    expect(auth.started, hasLength(1));
    expect(find.byType(OnboardingStoreScreen), findsOneWidget);
  });

  testWidgets('약관 동의를 저장해야 로그인하고, 실패하면 다시 시도할 수 있다', (tester) async {
    await open(tester, '/onboarding/login');
    auth.termsError = Exception();
    Future<void> agree() async {
      await tap(tester, '카카오로 계속하기');
      await tap(tester, '서비스 이용약관 동의');
      await tap(tester, '개인정보 수집 및 이용 동의');
      await tap(tester, '동의하고 시작하기');
    }

    await agree();
    expect(auth.started, isEmpty);
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.text('로그인하지 못했어요. 다시 시도해 주세요.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    auth.termsError = null;
    await agree();
    expect(auth.agreed, [
      {'SERVICE', 'PRIVACY'},
    ]);
    expect(auth.started, hasLength(1));
    expect(find.byType(OnboardingStoreScreen), findsOneWidget);
  });

  testWidgets('로그인에 실패하면 알리고, 취소하면 조용히 돌아온다', (tester) async {
    await open(tester, '/onboarding/login');
    auth.error = Exception();
    await tap(tester, '카카오로 계속하기');
    expect(find.text('로그인하지 못했어요. 다시 시도해 주세요.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    auth
      ..error = null
      ..result = null;
    await tap(tester, '카카오로 계속하기');
    expect(find.text('로그인하지 못했어요. 다시 시도해 주세요.'), findsNothing);
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(auth.requested, hasLength(2));
  });

  testWidgets('로그인 중에는 한 번만 요청하고, 결과 없이 돌아오면 다시 누를 수 있다', (tester) async {
    await open(tester, '/onboarding/login');
    auth.gate = Completer<void>();
    final first = auth.gate!;
    await tap(tester, '카카오로 계속하기');
    await tap(tester, 'Apple로 계속하기');
    expect(auth.requested, [SocialProvider.kakao]);

    await returnFromSettings(tester);
    await tester.pump(const Duration(seconds: 3));
    auth.gate = null;
    auth.result = loginResult(isNew: false, agreed: true);
    await tap(tester, '카카오로 계속하기');
    expect(find.byType(HomeScreen), findsOneWidget);
    first.complete();
    await tester.pumpAndSettle();
    expect(auth.started, hasLength(1));
  });

  testWidgets('약관을 저장하는 동안에는 앱에 돌아와도 다시 로그인할 수 없다', (tester) async {
    await open(tester, '/onboarding/login');
    final gate = auth.termsGate = Completer<void>();
    await tap(tester, '카카오로 계속하기');
    await tap(tester, '전체 동의');
    await tap(tester, '동의하고 시작하기');

    await returnFromSettings(tester);
    await tester.pump(const Duration(seconds: 3));
    await tap(tester, 'Apple로 계속하기');
    expect(auth.requested, [SocialProvider.kakao]);

    gate.complete();
    await tester.pumpAndSettle();
    expect(auth.started, hasLength(1));
    expect(find.byType(OnboardingStoreScreen), findsOneWidget);
  });

  testWidgets('로그인 결과가 늦게 와도 약관을 저장하는 동안에는 다시 로그인할 수 없다', (tester) async {
    await open(tester, '/onboarding/login');
    final social = auth.gate = Completer<void>();
    final terms = auth.termsGate = Completer<void>();
    await tap(tester, '카카오로 계속하기');
    await returnFromSettings(tester);
    await tester.pump(const Duration(seconds: 3));
    social.complete();
    await tester.pumpAndSettle();
    await tap(tester, '전체 동의');
    await tap(tester, '동의하고 시작하기');
    await tap(tester, 'Apple로 계속하기');
    expect(auth.requested, [SocialProvider.kakao]);

    terms.complete();
    await tester.pumpAndSettle();
    expect(auth.started, hasLength(1));
  });

  testWidgets('약관을 저장하는 동안 화면을 나가면 로그인하지 않는다', (tester) async {
    await open(tester, '/onboarding/login');
    final gate = auth.termsGate = Completer<void>();
    await tap(tester, '카카오로 계속하기');
    await tap(tester, '전체 동의');
    await tap(tester, '동의하고 시작하기');
    await tester.tap(find.byTooltip('뒤로가기'));
    await tester.pumpAndSettle();
    expect(find.byType(LoginScreen), findsNothing);

    gate.complete();
    await tester.pumpAndSettle();
    expect(auth.agreed, hasLength(1));
    expect(auth.started, isEmpty);
  });

  testWidgets('신규 가입을 그만두고 다른 수단의 기존 계정으로 로그인하면 홈으로 간다', (tester) async {
    await open(tester, '/onboarding/login');
    await tap(tester, '카카오로 계속하기');
    await tester.tapAt(const Offset(195, 20));
    await tester.pumpAndSettle();

    auth.result = loginResult(isNew: false, agreed: true);
    await tap(tester, 'Apple로 계속하기');
    expect(find.byType(HomeScreen), findsOneWidget);
  });

  for (final fails in [false, true]) {
    testWidgets('로그아웃 중 홈으로 옮겨도 ${fails ? "실패를 알린다" : "온보딩으로 간다"}', (
      tester,
    ) async {
      await open(tester, '/my', size: const Size(390, 1600));
      final gate = auth.logoutGate = Completer<void>();
      await tap(tester, '로그아웃');
      await tester.tap(
        find.descendant(
          of: find.byType(ReplyDialog),
          matching: find.widgetWithText(TextButton, '로그아웃'),
        ),
      );
      await tester.pumpAndSettle();
      await tap(tester, '홈');
      expect(find.byType(HomeScreen), findsOneWidget);

      fails ? gate.completeError(Exception()) : gate.complete();
      await tester.pumpAndSettle();
      expect(find.byType(SplashScreen), fails ? findsNothing : findsOneWidget);
      expect(
        find.text('로그아웃하지 못했어요. 잠시 후 다시 시도해 주세요'),
        fails ? findsOneWidget : findsNothing,
      );
    });
  }

  test('로그인하지 않았으면 키보드를 설정하던 중이어도 온보딩에서 시작한다', () async {
    for (final on in [false, true]) {
      enabled = on;
      for (final guide in ['/keyboard-guide', '/my/settings/keyboard-guide']) {
        resume = '$guide?resumed=true';
        expect(await findStartLocation(), '/onboarding');
      }
    }
  });

  testWidgets('쓰는 도중 로그인이 만료되면 온보딩으로 간다', (tester) async {
    await open(tester, '/');
    auth.onExpired!();
    await tester.pumpAndSettle();
    expect(find.byType(SplashScreen), findsOneWidget);
  });

  test('로그인한 채로 앱을 켜면 홈에서 시작한다', () async {
    expect(await findStartLocation(signedIn: true), '/');
    expect(await findStartLocation(), '/onboarding');
  });

  testWidgets('키보드가 꺼져 있으면 알리고 건너뛰어 로그인할 수 있다', (tester) async {
    await open(tester, '/onboarding/keyboard');
    await tap(tester, '다음');
    await tap(tester, '다음');
    await tap(tester, '설정 열기');
    await returnFromSettings(tester);
    expect(find.text('Reply 키보드가 꺼져 있어요'), findsOneWidget);
    expect(find.text('설정 다시 열기'), findsOneWidget);

    await tap(tester, '다시 보기');
    await tap(tester, '건너뛰기');
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.text('완료'), findsNothing);
  });

  testWidgets('꺼져 있다고 알린 뒤 직접 켜고 돌아와도 다음 화면으로 간다', (tester) async {
    await open(tester, '/onboarding/keyboard');
    await tap(tester, '다음');
    await tap(tester, '다음');
    await tap(tester, '설정 열기');
    await returnFromSettings(tester);
    expect(find.text('Reply 키보드가 꺼져 있어요'), findsOneWidget);

    enabled = true;
    await returnFromSettings(tester);
    expect(find.byType(KeyboardSwitchScreen), findsOneWidget);
  });

  testWidgets('건너뛰고 로그인하는 동안에는 키보드를 확인하지 않는다', (tester) async {
    await open(tester, '/onboarding/keyboard');
    await tap(tester, '다음');
    await tap(tester, '다음');
    await tap(tester, '설정 열기');
    await returnFromSettings(tester);
    await tap(tester, '다시 보기');
    await tap(tester, '건너뛰기');

    enabled = true;
    calls.clear();
    await returnFromSettings(tester);
    expect(calls, isEmpty);
    expect(find.byType(LoginScreen), findsOneWidget);
  });

  testWidgets('설정에 다녀오는 동안 앱이 종료돼도 하던 곳에서 이어간다', (tester) async {
    for (final (start, next) in [
      ('/onboarding/keyboard', KeyboardSwitchScreen),
      ('/my/settings/keyboard-guide', SettingsScreen),
      ('/keyboard-guide', HomeScreen),
    ]) {
      enabled = false;
      final signedIn = !start.startsWith('/onboarding');
      await tester.pumpWidget(const SizedBox());
      await open(tester, start);
      await tap(tester, '다음');
      await tap(tester, '다음');
      await tap(tester, '설정 열기');

      // 키보드를 켜지 않고 다시 열린 경우
      var location = await findStartLocation(signedIn: signedIn);
      await tester.pumpWidget(const SizedBox());
      await open(tester, location);
      expect(find.text('Reply 키보드가 꺼져 있어요'), findsOneWidget);
      await tap(tester, '설정 다시 열기');

      enabled = true;
      location = await findStartLocation(signedIn: signedIn);
      await tester.pumpWidget(const SizedBox());
      await open(tester, location);
      // 안내 화면을 거치지 않고 다음 화면이 바로 떠야 한다.
      expect(location, isNot(contains('resumed')));
      expect(find.byType(next), findsOneWidget, reason: start);
      expect(await findStartLocation(), '/onboarding');
    }

    await tester.pumpWidget(const SizedBox());
    await open(tester, '/onboarding/keyboard/switch');
    await tester.tap(find.byTooltip('뒤로가기'));
    await tester.pumpAndSettle();
    expect(find.byType(KeyboardGuideScreen), findsOneWidget);
  });

  testWidgets('설정을 열지 않고 앱을 전환하면 키보드를 확인하지 않는다', (tester) async {
    enabled = true;
    await open(tester, '/onboarding/keyboard');
    await returnFromSettings(tester);
    expect(calls, isEmpty);
    expect(find.byType(KeyboardGuideScreen), findsOneWidget);
  });

  testWidgets('필수 약관 두 개를 골라야 시작할 수 있다', (tester) async {
    await open(tester, '/onboarding/welcome-back');
    await tap(tester, 'Apple로 계속하기');
    expect(startButton(tester), isNull);
    expect(
      tester.getSemantics(find.text('전체 동의')),
      isSemantics(isEnabled: true, hasCheckedState: true, isChecked: false),
    );
    await tester.tap(find.textContaining('서비스 이용약관 동의'));
    await tester.pumpAndSettle();
    expect(startButton(tester), isNull);

    await tester.tap(find.byTooltip('개인정보 처리방침 보기'));
    await tester.pumpAndSettle();
    expect(find.byType(LegalDocumentScreen), findsOneWidget);
    await tester.tap(find.byTooltip('뒤로가기'));
    await tester.pumpAndSettle();

    await tester.tap(find.textContaining('개인정보 수집 및 이용 동의'));
    await tester.pumpAndSettle();
    expect(startButton(tester), isNotNull);
    await tap(tester, '전체 동의');
    await tap(tester, '전체 동의');
    expect(startButton(tester), isNull);
  });

  testWidgets('설정의 키보드 가이드는 끝나면 설정으로 돌아간다', (tester) async {
    await open(tester, '/my/settings');
    await tap(tester, '키보드 설정 가이드');
    expect(find.byType(KeyboardGuideScreen), findsOneWidget);
    await tap(tester, '건너뛰기');
    expect(find.byType(SettingsScreen), findsOneWidget);
  });

  testWidgets('키보드가 꺼져 있을 때만 홈에서 설정을 안내한다', (tester) async {
    await open(tester, '/');
    await tap(tester, '키보드 설정을 확인해 주세요');
    expect(find.byType(KeyboardGuideScreen), findsOneWidget);
    expect(find.text('건너뛰기'), findsNothing);
    await tester.tap(find.byTooltip('뒤로가기'));
    await tester.pumpAndSettle();
    expect(find.text('키보드 설정을 확인해 주세요'), findsOneWidget);

    enabled = true;
    await returnFromSettings(tester);
    expect(find.text('키보드 설정을 확인해 주세요'), findsNothing);

    enabled = false;
    await returnFromSettings(tester);
    expect(find.text('키보드 설정을 확인해 주세요'), findsOneWidget);
  });

  testWidgets('리포트 배너와 함께 뜨면 키보드 안내가 먼저 보인다', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...mockStoreData(),
          reportBannerProvider.overrideWith((ref) => YearMonth(2026, 12)),
        ],
        child: const ReplyApp(initialLocation: '/'),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      tester.getBottomLeft(find.text('키보드 설정을 확인해 주세요')).dy,
      lessThan(tester.getTopLeft(find.text('12월 리포트가 도착했어요')).dy),
    );
  });

  testWidgets('작은 화면과 큰 글자에서도 주요 버튼을 누를 수 있다', (tester) async {
    for (final (location, button) in [
      ('/onboarding/keyboard', '다음'),
      ('/onboarding/keyboard/switch', '다음'),
      ('/onboarding/login?done=2', '카카오로 계속하기'),
      ('/onboarding/welcome-back', '카카오로 계속하기'),
    ]) {
      await tester.pumpWidget(const SizedBox());
      await open(tester, location, size: const Size(320, 568), textScale: 2);
      expect(find.text(button).hitTestable(), findsOneWidget, reason: location);
      expect(tester.takeException(), isNull, reason: location);
    }
    await tap(tester, '카카오로 계속하기');
    await tester.ensureVisible(find.text('동의하고 시작하기'));
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox());
    await open(tester, '/', size: const Size(320, 568), textScale: 2);
    await tester.scrollUntilVisible(find.text('키보드 설정을 확인해 주세요'), 100);
    await tester.pumpAndSettle();
    await tap(tester, '키보드 설정을 확인해 주세요');
    expect(find.byType(KeyboardGuideScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
