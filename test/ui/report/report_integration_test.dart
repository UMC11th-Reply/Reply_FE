import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:reply/app/reply_app.dart';
import 'package:reply/data/repositories/mock_reply_repository.dart';
import 'package:reply/data/repositories/mock_report_repository.dart';
import 'package:reply/data/repositories/sample_replies.dart';
import 'package:reply/data/repositories/sample_replies_provider.dart';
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
import 'package:reply/ui/report/view_models/report_view_model.dart';
import 'package:reply/ui/report/views/monthly_report_screen.dart';
// 테스트용 메모리 저장소만 쓰므로 직접 의존성으로 추가하지 않는다.
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import '../../mock_repositories.dart';
import '../core/widget_support.dart';

const october = YearMonth(2026, 10);
const november = YearMonth(2026, 11);
const december = YearMonth(2026, 12);

// 한국 시간 2027년 1월 5일 정오. 도착 배너가 보이는 기간이다.
final january = DateTime.utc(2027, 1, 5, 3);

class _FailingReplies extends MockReplyRepository {
  _FailingReplies() : super(records: SampleReplies(january).records);
  @override
  Future<void> deleteReply(String id) async => throw StateError('삭제 실패');
  @override
  Future<void> deleteAllReplies({ReplyPeriod? period}) async =>
      throw StateError('삭제 실패');
}

/// 히스토리와 리포트가 같은 답글을 쓰게 한다.
List<Override> sharing(MockReplyRepository replies, {DateTime? at}) {
  final now = at ?? january;
  final samples = SampleReplies(now);
  return [
    ...mockStoreData(),
    clockProvider.overrideWithValue(() => now),
    replyRepositoryProvider.overrideWithValue(replies),
    reportRepositoryProvider.overrideWithValue(
      MockReportRepository(
        replies: replies,
        entries: samples.entries,
        texts: samples.texts,
        now: () => now,
      ),
    ),
  ];
}

MockReplyRepository samplesAt(DateTime now) =>
    MockReplyRepository(records: SampleReplies(now).records);

ProviderContainer container({MockReplyRepository? replies}) {
  final result = ProviderContainer.test(
    overrides: sharing(replies ?? samplesAt(january)),
  );
  // 리포트를 열어 둔 상태와 같이 구독해 삭제 후 갱신 여부를 확인한다.
  for (final month in [october, november, december]) {
    result.listen(monthlyReportProvider(month), (_, _) {});
  }
  return result;
}

Future<void> openApp(WidgetTester t, {DateTime? now}) async {
  // 라우터가 앱 전체에서 하나라 화면을 비워야 이전 실행의 상태가 남지 않는다.
  await t.pumpWidget(const SizedBox());
  await t.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: sharing(samplesAt(now ?? january), at: now),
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

  group('삭제 연동', () {
    test('개별 삭제가 그 달의 집계와 인용, 다음 달 비교에 바로 반영된다', () async {
      final c = container();
      Future<MonthlyReport> report(YearMonth month) =>
          c.read(monthlyReportProvider(month).future);

      final before = await report(november);
      final next = await report(december);
      final quote = before.praiseQuotes.first;
      expect(next.previousCounts!.total, before.counts.total);

      final deletion = c.read(replyDeletionProvider.notifier);
      expect(await deletion.deleteOne(quote.replyId), isTrue);

      final after = await report(november);
      expect(after.counts.total, before.counts.total - 1);
      expect(after.counts.praise, before.counts.praise - 1);
      expect(
        after.praiseQuotes.map((quote) => quote.replyId),
        isNot(contains(quote.replyId)),
      );
      expect(
        (await report(december)).previousCounts!.total,
        after.counts.total,
      );
      expect((await report(december)).counts.total, next.counts.total);
    });

    test('전체 삭제 후에도 발행된 달은 남고 0건으로 집계한다', () async {
      final c = container();
      c.listen(publishedReportsProvider, (_, _) {});
      final months = await c.read(publishedReportsProvider.future);
      expect(months.map((report) => report.month), [
        december,
        november,
        october,
      ]);
      c.listen(replyQueryProvider, (_, _) {});
      final deletion = c.read(replyDeletionProvider.notifier);
      expect(await deletion.deleteAll(), isTrue);
      c.invalidate(publishedReportsProvider);
      expect(await c.read(publishedReportsProvider.future), hasLength(3));
      for (final month in [december, november, october]) {
        final report = await c.read(monthlyReportProvider(month).future);
        expect(report.counts.total, 0);
        expect(report.summary, isNull);
        expect(report.praiseQuotes, isEmpty);
      }
    });

    test('삭제에 실패하면 집계를 바꾸거나 다시 조회하지 않는다', () async {
      final replies = _FailingReplies();
      final c = container(replies: replies);
      final before = await c.read(monthlyReportProvider(november).future);
      final deletion = c.read(replyDeletionProvider.notifier);
      await expectLater(
        deletion.deleteOne(before.praiseQuotes.first.replyId),
        throwsStateError,
      );
      c.listen(replyQueryProvider, (_, _) {});
      await expectLater(deletion.deleteAll(), throwsStateError);
      expect(
        await c.read(monthlyReportProvider(november).future),
        same(before),
      );
      expect(c.read(replyDeletionProvider), isFalse);
    });

    test('히스토리와 같은 기록을 쓰고 검색과 필터는 집계에 영향을 주지 않는다', () async {
      final replies = samplesAt(january);
      final c = container(replies: replies);
      final before = await c.read(monthlyReportProvider(november).future);
      final query = c.listen(replyQueryProvider, (_, _) {});
      c.listen(replyHistoryProvider, (_, _) {});
      final all = replies.records;
      Future<int> total() async =>
          (await c.read(replyHistoryProvider.future)).totalCount;
      expect(await total(), all.length);
      expect(
        before.counts.total,
        all.where((r) => YearMonth.of(r.createdAt) == november).length,
      );

      c.read(replyQueryProvider.notifier)
        ..search('라떼')
        ..toggle(ReplyFilter.praise);
      expect(query.read().isUnrestricted, isFalse);
      expect(await total(), lessThan(all.length));
      c.invalidate(monthlyReportProvider);
      final after = await c.read(monthlyReportProvider(november).future);
      expect(after.counts.total, before.counts.total);
    });
  });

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
    await openApp(t, now: DateTime.utc(2026, 12, 25));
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

  testWidgets('히스토리에서 전체 삭제한 뒤 리포트를 열면 0건으로 표시한다', (t) async {
    await openApp(t);
    await tap(t, find.text('다음에 볼게요'));
    await t.scrollUntilVisible(_allReplies, 250);
    await tap(t, _allReplies);
    expect(find.byType(ReplyHistoryScreen), findsOneWidget);
    await tap(t, find.text('전체 삭제'));
    await tap(t, find.text('삭제하기'));
    expect(find.text('아직 만든 답글이 없어요'), findsOneWidget);
    await t.tap(find.byTooltip('뒤로가기'));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.text('12월 리포트가 도착했어요'), -250);
    await tap(t, find.text('12월 리포트가 도착했어요'));
    expect(find.text('이 달에는 답글 단 리뷰가 없어요.'), findsOneWidget);
    await t.tap(find.byTooltip('뒤로가기'));
    await t.pumpAndSettle();
  });

  testWidgets('마이의 답글 내역은 실제 건수를 보여 주고 삭제하면 바뀐다', (t) async {
    await openApp(t);
    await tap(t, find.text('다음에 볼게요'));
    await tap(t, find.text('마이'));
    await t.scrollUntilVisible(find.text('답글 내역'), 160);
    final total = SampleReplies(january).records.length;
    expect(find.text('$total건'), findsOneWidget);
    await tap(t, find.text('답글 내역'));
    expect(find.text('답글 $total개'), findsOneWidget);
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
