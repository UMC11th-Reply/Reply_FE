import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reply/app/reply_app.dart';
import 'package:reply/data/repositories/store_repository.dart';
import 'package:reply/domain/models/store_info.dart';
import 'package:reply/ui/core/reply_buttons.dart';
import 'package:reply/ui/core/reply_theme.dart';
import 'package:reply/ui/my/my_screen.dart';
import 'package:reply/ui/onboarding/views/onboarding_store_screen.dart';
import 'package:reply/ui/store/views/reward_policy_screen.dart';
import 'package:reply/ui/store/views/store_menu_screen.dart';
import 'package:reply/ui/store/views/store_profile_screen.dart';

import '../core/widget_support.dart';

class _FakeStoreRepository extends MockStoreRepository {
  bool failFetch = false;
  bool failSave = false;
  int saveCount = 0;

  @override
  Future<StoreProfile> fetchProfile() {
    if (failFetch) throw Exception('불러오기 실패');
    return super.fetchProfile();
  }

  @override
  Future<void> saveProfile(StoreProfile profile) async {
    saveCount++;
    await Future<void>.delayed(const Duration(milliseconds: 100));
    if (failSave) throw Exception('저장 실패');
    await super.saveProfile(profile);
  }
}

Future<void> _open(
  WidgetTester tester,
  Widget screen,
  StoreRepository repository,
) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [storeRepositoryProvider.overrideWithValue(repository)],
      child: MaterialApp(
        theme: buildReplyTheme(),
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<void>(builder: (_) => screen),
              ),
              child: const Text('열기'),
            ),
          ),
        ),
      ),
    ),
  );
  await _reopen(tester);
}

Future<void> _reopen(WidgetTester tester) async {
  await tester.tap(find.text('열기'));
  await tester.pumpAndSettle();
}

ReplyButton _button(WidgetTester tester, String label) => tester
    .widgetList<ReplyButton>(find.byType(ReplyButton))
    .singleWhere((button) => button.label == label);

bool _selected(WidgetTester tester, String label) => tester
    .widget<ReplySelectChip>(find.widgetWithText(ReplySelectChip, label))
    .selected;

void main() {
  setUpAll(loadFont);

  late _FakeStoreRepository repository;
  setUp(() => repository = _FakeStoreRepository());

  group('가게 프로필', () {
    testWidgets('업종은 하나만, 앱은 여러 개 고르고 저장한 값을 다시 보여 준다', (tester) async {
      await _open(tester, const StoreProfileScreen(), repository);
      await tester.enterText(find.byType(TextField), '  새 가게 ');
      await tester.tap(find.text('한식'));
      await tester.tap(find.text('요기요'));
      await tester.pump();
      expect(_selected(tester, '한식'), isTrue);
      expect(_selected(tester, '카페, 디저트'), isFalse);
      expect(_selected(tester, '배민'), isTrue);
      expect(_selected(tester, '요기요'), isTrue);

      await tester.tap(find.text('저장'));
      await tester.pumpAndSettle();
      expect(find.byType(StoreProfileScreen), findsNothing);

      await _reopen(tester);
      expect(find.text('새 가게'), findsOneWidget);
      expect(_selected(tester, '한식'), isTrue);
    });

    testWidgets('가게 이름이 비어 있으면 저장할 수 없다', (tester) async {
      await _open(tester, const StoreProfileScreen(), repository);
      expect(_button(tester, '저장').onPressed, isNotNull);
      await tester.enterText(find.byType(TextField), '   ');
      await tester.pump();
      expect(_button(tester, '저장').onPressed, isNull);
    });

    testWidgets('저장 중에는 다시 누를 수 없고 실패하면 입력을 남긴다', (tester) async {
      repository.failSave = true;
      await _open(tester, const StoreProfileScreen(), repository);
      await tester.enterText(find.byType(TextField), '새 가게');
      await tester.pump();
      await tester.tap(find.text('저장'));
      await tester.pump();
      expect(_button(tester, '저장').onPressed, isNull);
      await tester.tap(find.byType(TextField), warnIfMissed: false);
      await tester.tap(find.text('한식'), warnIfMissed: false);
      await tester.pump();
      expect(tester.testTextInput.hasAnyClients, isFalse);
      expect(_selected(tester, '한식'), isFalse);
      await tester.pumpAndSettle();
      expect(repository.saveCount, 1);
      expect(find.textContaining('저장하지 못했어요'), findsOneWidget);
      expect(find.text('새 가게'), findsOneWidget);
    });

    testWidgets('불러오지 못하면 다시 시도할 수 있다', (tester) async {
      repository.failFetch = true;
      await _open(tester, const StoreProfileScreen(), repository);
      expect(find.text('저장'), findsNothing);
      repository.failFetch = false;
      await tester.tap(find.text('다시 시도'));
      await tester.pump();
      expect(find.text('다시 시도'), findsNothing);
      await tester.pumpAndSettle();
      expect(find.text('리플리 카페'), findsOneWidget);
    });

    testWidgets('저장하지 않고 나갈 때 확인한다', (tester) async {
      await _open(tester, const StoreProfileScreen(), repository);
      await tester.tap(find.text('한식'));
      await tester.pump();
      await tester.tap(find.byTooltip('뒤로가기'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('계속 수정하기'));
      await tester.pumpAndSettle();
      expect(find.byType(StoreProfileScreen), findsOneWidget);
      await tester.tap(find.byTooltip('뒤로가기'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('나가기'));
      await tester.pumpAndSettle();
      expect(find.byType(StoreProfileScreen), findsNothing);
      await _reopen(tester);
      expect(_selected(tester, '카페, 디저트'), isTrue);
    });
  });

  group('메뉴 등록', () {
    Future<void> add(WidgetTester tester, String name) async {
      await tester.enterText(find.byType(TextField), name);
      await tester.pump();
      await tester.tap(find.text('확인'));
      await tester.pump();
    }

    testWidgets('추가하고 지우면 개수가 바뀌고 저장한 목록이 남는다', (tester) async {
      await _open(tester, const StoreMenuScreen(), repository);
      expect(find.text('5'), findsOneWidget);
      await add(tester, '유자차');
      expect(find.text('6'), findsOneWidget);
      await tester.tap(find.byTooltip('크로플 삭제'));
      await tester.pump();
      expect(find.text('5'), findsOneWidget);
      await tester.tap(find.text('저장'));
      await tester.pumpAndSettle();
      await _reopen(tester);
      expect(find.text('유자차'), findsOneWidget);
      expect(find.text('크로플'), findsNothing);
    });

    testWidgets('이미 있는 메뉴와 빈칸, 20자 초과는 추가되지 않는다', (tester) async {
      await _open(tester, const StoreMenuScreen(), repository);
      await add(tester, ' 크로플 ');
      expect(find.text('이미 등록한 메뉴예요'), findsOneWidget);
      await add(tester, '   ');
      expect(find.text('메뉴 이름을 적어 주세요'), findsOneWidget);
      expect(find.text('5'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '가' * 25);
      await tester.pump();
      expect(find.text('20/20'), findsOneWidget);
    });

    testWidgets('추가하지 않은 메뉴가 입력칸에 있으면 나갈 때 확인한다', (tester) async {
      await _open(tester, const StoreMenuScreen(), repository);
      await tester.enterText(find.byType(TextField), '유자차');
      await tester.pump();
      await tester.tap(find.byTooltip('뒤로가기'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('계속 수정하기'));
      await tester.pumpAndSettle();
      expect(find.text('유자차'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '');
      await tester.pump();
      await tester.tap(find.byTooltip('뒤로가기'));
      await tester.pumpAndSettle();
      expect(find.byType(StoreMenuScreen), findsNothing);
    });

    testWidgets('입력칸에 남은 메뉴도 함께 저장하고, 중복이면 저장하지 않는다', (tester) async {
      await _open(tester, const StoreMenuScreen(), repository);
      await tester.enterText(find.byType(TextField), '크로플');
      await tester.tap(find.text('저장'));
      await tester.pumpAndSettle();
      expect(find.text('이미 등록한 메뉴예요'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '유자차');
      await tester.tap(find.text('저장'));
      await tester.pumpAndSettle();
      expect(find.byType(StoreMenuScreen), findsNothing);
      expect(await repository.fetchMenus(), contains('유자차'));
    });

    testWidgets('모두 지우면 빈 목록 문구를 보여 준다', (tester) async {
      await repository.saveMenus(['크로플']);
      await _open(tester, const StoreMenuScreen(), repository);
      await tester.tap(find.byTooltip('크로플 삭제'));
      await tester.pump();
      expect(find.text('아직 등록한 메뉴가 없어요'), findsOneWidget);
    });
  });

  testWidgets('보상 정책과 연락처를 비워도 저장한다', (tester) async {
    await _open(tester, const RewardPolicyScreen(), repository);
    await tester.enterText(find.byType(TextField).first, '');
    await tester.pump();
    await tester.tap(find.text('저장'));
    await tester.pumpAndSettle();
    expect(find.byType(RewardPolicyScreen), findsNothing);
    expect(await repository.fetchRewardPolicy(), const RewardPolicy());
  });

  group('온보딩 가게 정보', () {
    testWidgets('이름과 업종을 채워야 저장하고 시작한다', (tester) async {
      var finished = 0;
      await _open(
        tester,
        OnboardingStoreScreen(onFinished: () => finished++),
        repository,
      );
      await tester.enterText(find.byType(TextField), '새 가게');
      await tester.pump();
      expect(_button(tester, '저장하고 시작하기').onPressed, isNull);
      await tester.tap(find.text('치킨'));
      await tester.pump();
      await tester.tap(find.text('저장하고 시작하기'));
      await tester.pumpAndSettle();
      expect(finished, 1);
      expect((await repository.fetchProfile()).category, StoreCategory.chicken);
    });

    testWidgets('건너뛰면 저장하지 않고 넘어간다', (tester) async {
      var finished = 0;
      await _open(
        tester,
        OnboardingStoreScreen(onFinished: () => finished++),
        repository,
      );
      await tester.tap(find.text('건너뛰기'));
      await tester.pumpAndSettle();
      expect(finished, 1);
      expect(repository.saveCount, 0);
    });
  });

  testWidgets('마이에서 가게 정보 화면을 열고 돌아온다', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: ReplyApp()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('마이'));
    await tester.pumpAndSettle();
    for (final (label, screen) in [
      ('가게 프로필 수정', StoreProfileScreen),
      ('메뉴 등록', StoreMenuScreen),
      ('보상 정책', RewardPolicyScreen),
    ]) {
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      expect(find.byType(screen), findsOneWidget);
      await tester.tap(find.byTooltip('뒤로가기'));
      await tester.pumpAndSettle();
      expect(find.byType(MyScreen), findsOneWidget);
    }
    await tester.tap(find.text('홈'));
    await tester.pumpAndSettle();
  });

  testWidgets('저장한 가게 이름만 마이와 홈에 보인다', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [storeRepositoryProvider.overrideWithValue(repository)],
        child: const ReplyApp(),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('리플리 카페 사장님,'), findsOneWidget);
    await tester.tap(find.text('마이'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('가게 프로필 수정'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '버린 이름');
    await tester.pump();
    await tester.tap(find.byTooltip('뒤로가기'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('나가기'));
    await tester.pumpAndSettle();
    expect(find.text('리플리 카페'), findsOneWidget);

    await tester.tap(find.text('가게 프로필 수정'));
    await tester.pumpAndSettle();
    expect(find.text('버린 이름'), findsNothing);
    await tester.enterText(find.byType(TextField), '새 가게');
    await tester.pump();
    await tester.tap(find.text('저장'));
    await tester.pumpAndSettle();
    expect(find.text('새 가게'), findsOneWidget);
    await tester.tap(find.text('홈'));
    await tester.pumpAndSettle();
    expect(find.text('새 가게 사장님,'), findsOneWidget);
  });
}
