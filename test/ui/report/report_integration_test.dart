import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:reply/app/reply_app.dart';
import 'package:reply/data/clock.dart';
import 'package:reply/data/services/report_arrival_store.dart';
import 'package:reply/domain/models/monthly_report.dart';
import 'package:reply/domain/models/reply_record.dart';
import 'package:reply/ui/core/reply_feedback.dart';
import 'package:reply/ui/core/reply_rows.dart';
import 'package:reply/ui/core/reply_tokens.dart';
import 'package:reply/ui/history/reply_history_screen.dart';
import 'package:reply/ui/history/reply_history_view_model.dart';
import 'package:reply/ui/home/home_screen.dart';
import 'package:reply/ui/home/widgets/recent_replies_section.dart';
import 'package:reply/ui/my/my_screen.dart';
import 'package:reply/ui/onboarding/keyboard_guide_screen.dart';
import 'package:reply/ui/report/view_models/report_view_model.dart';
import 'package:reply/ui/report/views/monthly_report_screen.dart';
// 테스트용 메모리 저장소만 쓰므로 직접 의존성으로 추가하지 않는다.
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import '../../mock_repositories.dart';
import '../../mock_reply_repository.dart';
import '../../report_support.dart';
import '../core/widget_support.dart';

// 한국 시간 2027년 1월 5일 정오. 도착 배너가 보이는 기간이다.
DateTime january() => DateTime.utc(2027, 1, 5, 3);

class _FailingReplies extends MockReplyRepository {
  @override
  Future<void> deleteReply(String id) async => throw StateError('삭제 실패');
  @override
  Future<void> deleteAllReplies({ReplyPeriod? period}) async =>
      throw StateError('삭제 실패');
}

Future<void> openApp(
  WidgetTester t, {
  DateTime Function() now = january,
  MockReplyRepository? replies,
  List<MonthlyReport>? reports,
}) async {
  // 라우터가 앱 전체에서 하나라 화면을 비워야 이전 실행의 상태가 남지 않는다.
  await t.pumpWidget(const SizedBox());
  await t.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: [
        ...mockStoreData(),
        clockProvider.overrideWithValue(now),
        replyRepositoryProvider.overrideWithValue(
          replies ?? MockReplyRepository(),
        ),
        reportRepositoryProvider.overrideWithValue(
          FakeReportRepository(reports: reports, now: now),
        ),
      ],
      child: const ReplyApp(initialLocation: '/'),
    ),
  );
  await t.pumpAndSettle();
}

Future<void> tap(WidgetTester t, Finder target) async {
  await t.ensureVisible(target);
  await t.pumpAndSettle();
  await t.tap(target.hitTestable());
  await t.pumpAndSettle();
}

/// 홈의 공지에도 [전체보기]가 있어 최근 만든 답글의 것만 찾는다.
final _allReplies = find.descendant(
  of: find.byType(RecentRepliesSection),
  matching: find.text('전체보기'),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadFont);
  setUp(
    () => SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty(),
  );
  tearDown(() => SharedPreferencesAsyncPlatform.instance = null);

  for (final failing in [false, true]) {
    test(
      '답글 삭제에 ${failing ? '실패하면 리포트를 그대로 둔다' : '성공하면 리포트를 다시 받는다'}',
      () async {
        final reports = FakeReportRepository(now: january);
        final container = ProviderContainer.test(
          overrides: [
            replyRepositoryProvider.overrideWithValue(
              failing ? _FailingReplies() : MockReplyRepository(),
            ),
            reportRepositoryProvider.overrideWithValue(reports),
          ],
        );
        // 리포트와 히스토리를 열어 둔 상태다.
        container.listen(monthlyReportProvider(december), (_, _) {});
        container.listen(replyQueryProvider, (_, _) {});
        Future<MonthlyReport> report() =>
            container.read(monthlyReportProvider(december).future);
        final deletion = container.read(replyDeletionProvider.notifier);
        for (final delete in [
          () => deletion.deleteOne('sample-1'),
          deletion.deleteAll,
        ]) {
          final before = await report();
          reports.reports[december] = sampleReport(december, praise: 1);
          reports.requested.clear();
          if (failing) {
            await expectLater(delete(), throwsStateError);
            expect(await report(), same(before));
            expect(reports.requested, isEmpty);
          } else {
            expect(await delete(), isTrue);
            expect(await report(), same(reports.reports[december]));
            expect(reports.requested, [december]);
          }
        }
      },
    );
  }

  group('도착 기록', () {
    const scope = (userId: 'user', storeId: 'store');

    test('앱을 다시 켜도 남고 사용자, 가게, 연월별로 구분한다', () async {
      await LocalReportArrivalStore().markShown(scope, november);
      // 앱 재시작처럼 저장소 객체를 새로 만들어 읽는다.
      final restarted = LocalReportArrivalStore();
      expect(await restarted.wasShown(scope, november), isTrue);
      for (final (other, month) in [
        (scope, december),
        ((userId: 'other', storeId: 'store'), november),
        ((userId: 'user', storeId: 'other'), november),
      ]) {
        expect(await restarted.wasShown(other, month), isFalse);
      }
    });

    test('ID에 구분자가 있어도 다른 가게의 기록과 겹치지 않는다', () async {
      final store = LocalReportArrivalStore();
      await store.markShown((userId: 'a/b', storeId: 'c'), november);
      expect(
        await store.wasShown((userId: 'a', storeId: 'b/c'), november),
        isFalse,
      );
    });
  });

  testWidgets('팝업을 시안(13:12864)처럼 화면 한가운데에 표시한다', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(390, 844);
    t.view.padding = const FakeViewPadding(top: 47, bottom: 34);
    addTearDown(t.view.reset);
    await openApp(t);
    final surface = find
        .descendant(of: find.byType(Dialog), matching: find.byType(Material))
        .first;
    expect(t.getRect(surface), const Rect.fromLTWH(35, 295, 320, 254));
    await tap(t, find.text('다음에 볼게요'));
  });

  testWidgets('팝업은 재시작 후 반복하지 않고 홈 배너는 같은 달의 리포트를 연다', (t) async {
    await openApp(t);
    expect(find.byType(ReplyDialog), findsOneWidget);
    await tap(t, find.text('리포트 보기'));
    expect(find.text('2026년 12월'), findsOneWidget);
    await t.tap(find.byTooltip('뒤로가기'));
    await t.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);

    await openApp(t);
    expect(find.byType(ReplyDialog), findsNothing);
    await tap(t, find.text('12월 리포트가 도착했어요'));
    expect(find.text('2026년 12월'), findsOneWidget);
    expect(find.text('고쳐볼 점'), findsOneWidget);
    await t.tap(find.byTooltip('뒤로가기'));
    await t.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);
  });

  testWidgets('마이에서 최신 리포트를 열고 돌아오며 기간이 지난 배너는 숨긴다', (t) async {
    await openApp(t, now: () => DateTime.utc(2026, 12, 25));
    await tap(t, find.text('다음에 볼게요'));
    expect(find.textContaining('리포트가 도착했어요'), findsNothing);
    await tap(t, find.text('마이'));
    await t.scrollUntilVisible(find.text('월별 리포트'), 160);
    await tap(t, find.text('월별 리포트'));
    expect(find.text('2026년 11월'), findsOneWidget);
    expect(find.text('38'), findsOneWidget);
    expect(find.text('고쳐볼 점'), findsNothing);
    await t.tap(find.byTooltip('뒤로가기'));
    await t.pumpAndSettle();
    expect(find.byType(MyScreen), findsOneWidget);
    await tap(t, find.text('홈'));
  });

  testWidgets('리뷰 보기는 히스토리에서 그 달의 포장 불만을 보여 준다', (t) async {
    ReplyRecord packaging(String id, DateTime createdAt) => ReplyRecord(
      id: id,
      createdAt: createdAt,
      situation: ReviewSituation.complaint,
      causes: const [ReviewCause.packaging],
      review: '$id 포장이 아쉬웠어요.',
      reply: '더 꼼꼼히 포장할게요.',
    );
    await openApp(
      t,
      replies: MockReplyRepository(
        records: [
          packaging('11월', DateTime(2026, 11, 20, 12)),
          packaging('12월', DateTime(2026, 12, 20, 12)),
        ],
      ),
    );
    await tap(t, find.text('리포트 보기'));
    await tap(t, find.text('리뷰 보기').first);
    expect(find.byType(ReplyHistoryScreen), findsOneWidget);
    expect(find.text('답글 1개'), findsOneWidget);
    expect(find.textContaining('12월 포장이'), findsOneWidget);
    await t.tap(find.byTooltip('뒤로가기'));
    await t.pumpAndSettle();
    expect(find.text('2026년 12월'), findsOneWidget);
    await t.tap(find.byTooltip('뒤로가기'));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(_allReplies, 250);
    await tap(t, _allReplies);
    expect(find.text('답글 2개'), findsOneWidget);
    await t.tap(find.byTooltip('뒤로가기'));
    await t.pumpAndSettle();
  });

  testWidgets('리포트가 없으면 키보드 설정 가이드로 안내하고 돌아올 수 있다', (t) async {
    await openApp(t, reports: []);
    await tap(t, find.text('마이'));
    await t.scrollUntilVisible(find.text('월별 리포트'), 160);
    await tap(t, find.text('월별 리포트'));
    expect(find.text('12월 리포트가 없어요'), findsOneWidget);
    await tap(t, find.text('키보드 설정 가이드 보기'));
    expect(find.byType(KeyboardGuideScreen), findsOneWidget);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.text('12월 리포트가 없어요'), findsOneWidget);
    await t.tap(find.byTooltip('뒤로가기'));
    await t.pumpAndSettle();
    await tap(t, find.text('홈'));
  });

  testWidgets('마이의 답글 내역은 실제 건수를 보여 주고 삭제하면 바뀐다', (t) async {
    await openApp(t);
    await tap(t, find.text('다음에 볼게요'));
    await tap(t, find.text('마이'));
    await t.scrollUntilVisible(find.text('답글 내역'), 160);
    expect(find.text('4건'), findsOneWidget);
    await tap(t, find.text('답글 내역'));
    expect(find.text('답글 4개'), findsOneWidget);
    await tap(t, find.text('전체 삭제'));
    await tap(t, find.text('삭제하기'));
    await t.tap(find.byTooltip('뒤로가기'));
    await t.pumpAndSettle();
    expect(find.text('0건'), findsOneWidget);
    await tap(t, find.text('홈'));
  });

  testWidgets('주소로 바로 열어도 해당 월을 보여 주고 뒤로가면 홈으로 간다', (t) async {
    await openApp(t);
    await tap(t, find.text('다음에 볼게요'));
    final router = GoRouter.of(t.element(find.byType(HomeScreen)));
    for (final (path, label) in [
      ('/reports/2026-11', '2026년 11월'),
      ('/reports/invalid', '2026년 12월'),
    ]) {
      router.go(path);
      await t.pumpAndSettle();
      expect(find.byType(MonthlyReportScreen), findsOneWidget);
      expect(find.text(label), findsOneWidget);
      await t.tap(find.byTooltip('뒤로가기'));
      await t.pumpAndSettle();
      expect(find.byType(HomeScreen), findsOneWidget);
    }
  });

  testWidgets('건수 행의 점 색을 지정하지 않으면 기존 색을 유지한다', (t) async {
    await mount(t, const ReplyCountRow(label: '예시', count: '1건'));
    final dot = t.widget<DecoratedBox>(
      find.descendant(
        of: find.byType(ReplyCountRow),
        matching: find.byType(DecoratedBox),
      ),
    );
    expect((dot.decoration as BoxDecoration).color, ReplyColors.main500);
  });
}
