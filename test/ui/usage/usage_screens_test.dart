import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:reply/data/clock.dart';
import 'package:reply/data/repositories/phrase_repository.dart';
import 'package:reply/data/repositories/usage_repository.dart';
import 'package:reply/data/services/reward_ad_service.dart';
import 'package:reply/domain/models/reply_usage.dart';
import 'package:reply/ui/core/reply_theme.dart';
import 'package:reply/ui/core/reply_tokens.dart';
import 'package:reply/ui/home/home_screen.dart';
import 'package:reply/ui/template/view_models/phrase_account_view_model.dart';
import 'package:reply/ui/usage/view_models/ad_reward_view_model.dart';
import 'package:reply/ui/usage/views/ad_reward_dialog.dart';
import 'package:reply/ui/usage/views/usage_calendar.dart';
import 'package:reply/ui/usage/views/usage_hero_card.dart';
import 'package:reply/ui/usage/views/usage_screen.dart';

import '../../mock_repositories.dart';
import '../core/widget_support.dart';
import '../template/phrase_test_support.dart';

class _FakeUsageRepository implements UsageRepository {
  _FakeUsageRepository(this.usage);
  ReplyUsage usage;
  bool failFetch = false;
  bool failReward = false;
  bool rewardMissing = false;

  @override
  Future<ReplyUsage> fetch() async {
    if (failFetch) throw Exception('불러오기 실패');
    return usage;
  }

  @override
  Future<ReplyUsage> receiveAdReward(ReplyUsage before) async {
    if (rewardMissing) throw const AdRewardNotReceived();
    if (failReward) throw Exception('지급 실패');
    return usage = usage.copyWith(adCount: usage.adCount + adRewardCount);
  }
}

class _FakeAd implements RewardAdService {
  int showCount = 0;
  late Completer<RewardAdResult> closed;

  @override
  Future<RewardAdResult> show() {
    showCount++;
    closed = Completer();
    return closed.future;
  }
}

ReplyUsage _usage(int remaining) => ReplyUsage(
  today: DateTime(2026, 11, 22),
  usedCount: 30 - remaining,
  dailyCounts: remaining == 30 ? const {} : {22: 30 - remaining},
);

void main() {
  setUpAll(loadFont);

  late _FakeUsageRepository repository;
  late _FakeAd ad;
  setUp(() {
    repository = _FakeUsageRepository(_usage(21));
    ad = _FakeAd();
  });

  Future<void> open(WidgetTester tester, {String location = '/'}) async {
    final router = GoRouter(
      initialLocation: location,
      routes: [
        GoRoute(
          path: '/',
          builder: (context, _) => Scaffold(
            body: HomeScreen(
              onTicket: () => openAdReward(context),
              onUsage: () => context.push('/usage'),
            ),
          ),
        ),
        GoRoute(path: '/usage', builder: (_, _) => const UsageScreen()),
        GoRoute(path: '/replies', builder: (_, _) => const Text('답글 목록')),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          usageRepositoryProvider.overrideWithValue(repository),
          rewardAdServiceProvider.overrideWithValue(ad),
        ],
        child: MaterialApp.router(
          theme: buildReplyTheme(),
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  for (final (remaining, isLow) in [(0, true), (3, true), (4, false)]) {
    testWidgets('남은 답글이 $remaining회면 부족 카드가 ${isLow ? '보인다' : '안 보인다'}', (
      tester,
    ) async {
      repository.usage = _usage(remaining);
      await open(tester);
      final label = tester.widget<Text>(find.text('$remaining회'));
      expect(label.style?.color, isLow ? ReplyColors.error : ReplyColors.white);
      await tap(tester, find.text('$remaining회'));
      expect(find.byType(UsageScreen), findsOneWidget);
      final hero = tester.widget<ColoredBox>(
        find
            .descendant(
              of: find.byType(UsageHeroCard),
              matching: find.byType(ColoredBox),
            )
            .first,
      );
      expect(hero.color, isLow ? ReplyColors.error : ReplyColors.main500);
    });
  }

  testWidgets('광고를 끝까지 보면 5회를 받고 토스트로 알린다', (tester) async {
    await open(tester);
    await tap(tester, find.byTooltip('크레딧'));
    expect(find.text('26회'), findsOneWidget);
    await tester.tap(find.text('광고 보기'));
    await tester.pump();
    await tester.tap(find.text('광고 불러오는 중'));
    await tester.tapAt(const Offset(5, 5));
    await tester.pump();
    expect(ad.showCount, 1);
    expect(find.byType(AdRewardDialog), findsOneWidget);
    ad.closed.complete(RewardAdResult.completed);
    await tester.pumpAndSettle();
    expect(find.byType(AdRewardDialog), findsNothing);
    expect(find.text('AI 답글 5회를 받았어요'), findsOneWidget);
    expect(find.text('26회'), findsOneWidget);
  });

  for (final result in [RewardAdResult.dismissed, RewardAdResult.failed]) {
    testWidgets('광고 결과가 ${result.name}이면 안내 없이 팝업을 그대로 둔다', (tester) async {
      await open(tester, location: '/usage');
      await tap(tester, find.text('광고 보고 5회 받기'));
      await tester.tap(find.text('광고 보기'));
      await tester.pump();
      ad.closed.complete(result);
      await tester.pumpAndSettle();
      expect(find.text('광고 보기'), findsOneWidget);
      expect(find.text('광고는 횟수 제한 없이 볼 수 있어요'), findsOneWidget);
      expect(find.textContaining('못했어요'), findsNothing);
      await tap(tester, find.text('다음에 볼게요'));
      expect(find.text('21회'), findsOneWidget);
      expect(find.text('+0회'), findsOneWidget);
    });
  }

  testWidgets('광고는 봤는데 답글을 못 받으면 광고 없이 다시 받는다', (tester) async {
    repository.failReward = true;
    await open(tester);
    await tap(tester, find.byTooltip('크레딧'));
    await tester.tap(find.text('광고 보기'));
    await tester.pump();
    ad.closed.complete(RewardAdResult.completed);
    await tester.pumpAndSettle();
    repository.failReward = false;
    await tap(tester, find.text('답글 다시 받기'));
    expect(ad.showCount, 1);
    expect(repository.usage.adCount, adRewardCount);
    expect(find.text('AI 답글 5회를 받았어요'), findsOneWidget);
  });

  testWidgets('광고를 보기 전 사용량을 확인하지 못하면 광고를 띄우지 않는다', (tester) async {
    await open(tester);
    await tap(tester, find.byTooltip('크레딧'));
    repository.failFetch = true;
    await tap(tester, find.text('광고 보기'));
    expect(ad.showCount, 0);
    expect(find.text('광고 보기'), findsOneWidget);
  });

  testWidgets('키보드에서 답글을 쓰고 앱으로 돌아오면 줄어든 횟수를 보여 준다', (tester) async {
    await open(tester);
    expect(find.text('21회'), findsOneWidget);
    repository.usage = _usage(20);
    tester.binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text('20회'), findsOneWidget);
  });

  testWidgets('다시 확인해도 보상이 없으면 새 광고를 볼 수 있다', (tester) async {
    repository.rewardMissing = true;
    await open(tester);
    await tap(tester, find.byTooltip('크레딧'));
    await tester.tap(find.text('광고 보기'));
    await tester.pump();
    ad.closed.complete(RewardAdResult.completed);
    await tester.pumpAndSettle();
    await tap(tester, find.text('답글 다시 받기'));
    await tester.tap(find.text('광고 보기'));
    await tester.pump();
    expect(ad.showCount, 2);
    ad.closed.complete(RewardAdResult.dismissed);
    await tester.pumpAndSettle();
  });

  testWidgets('답글을 못 받고 팝업을 닫아도 다시 열면 광고 없이 받는다', (tester) async {
    repository.failReward = true;
    await open(tester);
    await tap(tester, find.byTooltip('크레딧'));
    await tester.tap(find.text('광고 보기'));
    await tester.pump();
    ad.closed.complete(RewardAdResult.completed);
    await tester.pumpAndSettle();
    await tap(tester, find.text('다음에 볼게요'));
    expect(find.text('답글 다시 받기'), findsNothing);

    repository.failReward = false;
    await tap(tester, find.byTooltip('크레딧'));
    await tap(tester, find.text('답글 다시 받기'));
    expect(ad.showCount, 1);
    expect(repository.usage.adCount, adRewardCount);

    await tester.pumpAndSettle(const Duration(seconds: 5));
    await tap(tester, find.byTooltip('크레딧'));
    expect(find.text('광고 보기'), findsOneWidget);
  });

  test('다른 계정으로 로그인하면 앞 회원이 못 받은 보상을 잊는다', () async {
    repository.failReward = true;
    final container = ProviderContainer.test(
      overrides: [
        usageRepositoryProvider.overrideWithValue(repository),
        rewardAdServiceProvider.overrideWithValue(ad),
        phraseRepositoryProvider.overrideWithValue(FakePhraseRepository()),
      ],
    );
    await container.read(phraseAccountProvider.future);
    container.listen(adRewardViewModelProvider, (_, _) {});
    final watching = container
        .read(adRewardViewModelProvider.notifier)
        .watchAd();
    await pumpEventQueue();
    ad.closed.complete(RewardAdResult.completed);
    await watching;
    expect(
      container.read(adRewardViewModelProvider),
      AdRewardStatus.rewardFailed,
    );

    await container.read(phraseAccountProvider.notifier).signIn('2');
    expect(container.read(adRewardViewModelProvider), AdRewardStatus.idle);
  });

  test('달이 바뀌면 사용 기록과 광고로 받은 답글을 새로 시작한다', () async {
    var now = DateTime(2026, 11, 30);
    final repository = MockUsageRepository(() => now);
    expect((await repository.fetch()).usedCount, isPositive);
    now = DateTime(2026, 12, 1);
    final usage = await repository.receiveAdReward(ReplyUsage(today: now));
    expect(usage.today.month, 12);
    expect(usage.usedCount, 0);
    expect(usage.adCount, adRewardCount);
  });

  testWidgets('앱을 켜 둔 채 달이 바뀌면 다시 열 때 새 달을 보여 준다', (tester) async {
    var now = DateTime(2026, 11, 30);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          clockProvider.overrideWithValue(() => now),
          usageRepositoryProvider.overrideWithValue(
            MockUsageRepository(() => now),
          ),
        ],
        child: MaterialApp(theme: buildReplyTheme(), home: const UsageScreen()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('11월에 Reply로'), findsOneWidget);
    now = DateTime(2026, 12, 1);
    tester.binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.textContaining('12월에는 아직'), findsOneWidget);
  });

  testWidgets('앱을 켜 둔 채 자정이 지나면 새 달을 보여 준다', (tester) async {
    var now = DateTime(2026, 11, 30, 23, 59);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          clockProvider.overrideWithValue(() => now),
          usageRepositoryProvider.overrideWithValue(
            MockUsageRepository(() => now),
          ),
        ],
        child: MaterialApp(theme: buildReplyTheme(), home: const UsageScreen()),
      ),
    );
    await tester.pumpAndSettle();
    now = DateTime(2026, 12, 1, 0, 0, 1);
    await tester.pump(const Duration(minutes: 2));
    await tester.pumpAndSettle();
    expect(find.textContaining('12월에는 아직'), findsOneWidget);
  });

  testWidgets('작은 화면에서 글자를 3배로 키워도 넘치지 않는다', (tester) async {
    tester.view
      ..physicalSize = const Size(320, 568)
      ..devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 3;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await open(tester, location: '/usage');
    final day = find.text('22');
    await tester.ensureVisible(day);
    expect(tester.getRect(day).width, lessThanOrEqualTo(40));
    openAdReward(tester.element(find.byType(UsageScreen)));
    await tester.pumpAndSettle();
    expect(find.text('26회'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('상세의 네 숫자가 서로 맞고, 불러오지 못하면 다시 시도한다', (tester) async {
    repository
      ..usage = await MockUsageRepository(() => DateTime(2026, 11, 22)).fetch()
      ..failFetch = true;
    await open(tester, location: '/usage');
    repository.failFetch = false;
    await tap(tester, find.text('다시 시도'));
    expect(find.text('11월에 Reply로\n답글 14개를 썼어요'), findsOneWidget);
    for (final value in ['21회', '30회', '+5회', '-14회']) {
      expect(find.text(value), findsOneWidget);
    }
  });

  testWidgets('홈에서 사용량을 불러오지 못하면 숫자 대신 줄표를 보여 준다', (tester) async {
    repository.failFetch = true;
    await open(tester);
    expect(find.text('—'), findsOneWidget);
    repository.failFetch = false;
    await tap(tester, find.text('남은 AI 답글'));
    await tap(tester, find.text('다시 시도'));
    expect(find.text('21회'), findsOneWidget);
  });

  testWidgets('상세에서 만든 답글 목록으로 이동한다', (tester) async {
    await open(tester, location: '/usage');
    await tester.ensureVisible(find.text('만든 답글 모두 보기'));
    await tester.pumpAndSettle();
    await tap(tester, find.text('만든 답글 모두 보기'));
    expect(find.text('답글 목록'), findsOneWidget);
  });

  testWidgets('이번 달에 쓴 답글이 없으면 빈 문구를 보여 준다', (tester) async {
    repository.usage = _usage(30);
    await open(tester, location: '/usage');
    expect(find.textContaining('아직'), findsOneWidget);
  });

  for (final (today, days, firstColumn) in [
    (DateTime(2026, 2, 28), 28, 0),
    (DateTime(2028, 2, 1), 29, 2),
    (DateTime(2026, 11, 22), 30, 0),
    (DateTime(2026, 8, 31), 31, 6),
  ]) {
    testWidgets('${today.year}년 ${today.month}월 달력은 $days일까지 맞는 요일에 그린다', (
      tester,
    ) async {
      await mount(
        tester,
        SingleChildScrollView(
          child: UsageCalendar(
            usage: ReplyUsage(today: today),
            onShowReplies: noop,
          ),
        ),
      );
      expect(find.text('$days'), findsOneWidget);
      expect(find.text('${days + 1}'), findsNothing);
      const weekdays = ['일', '월', '화', '수', '목', '금', '토'];
      expect(
        tester.getCenter(find.bySemanticsLabel(RegExp('월 1일'))).dx,
        closeTo(tester.getCenter(find.text(weekdays[firstColumn])).dx, 0.5),
      );
    });
  }
}
