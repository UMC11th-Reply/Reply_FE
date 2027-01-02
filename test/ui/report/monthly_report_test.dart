import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reply/data/clock.dart';
import 'package:reply/data/services/report_arrival_store.dart';
import 'package:reply/domain/models/monthly_report.dart';
import 'package:reply/domain/models/reply_record.dart';
import 'package:reply/ui/core/reply_feedback.dart';
import 'package:reply/ui/core/reply_rows.dart';
import 'package:reply/ui/core/reply_theme.dart';
import 'package:reply/ui/core/reply_tokens.dart';
import 'package:reply/ui/history/reply_history_view_model.dart';
import 'package:reply/ui/report/view_models/report_view_model.dart';
import 'package:reply/ui/report/views/monthly_report_screen.dart';
import 'package:reply/ui/report/widgets/report_arrival_listener.dart';
import 'package:reply/ui/report/widgets/report_sections.dart';

import '../../report_support.dart';
import '../core/widget_support.dart';

class _MemoryStore implements ReportArrivalStore {
  final shown = <(ReportArrivalScope, YearMonth)>{};
  bool failing = false;

  @override
  Future<bool> wasShown(ReportArrivalScope scope, YearMonth month) async =>
      shown.contains((scope, month));

  @override
  Future<void> markShown(ReportArrivalScope scope, YearMonth month) async {
    if (failing) throw StateError('저장 실패');
    shown.add((scope, month));
  }
}

/// 12월 리포트까지 도착한 뒤.
DateTime january() => DateTime.utc(2027, 1, 20);

MonthlyReportScreen screen({
  VoidCallback onBack = noop,
  Future<void> Function()? onOpenHistory,
  VoidCallback onKeyboardGuide = noop,
  YearMonth? initialMonth,
  ValueChanged<String>? onAddNotice,
}) => MonthlyReportScreen(
  onBack: onBack,
  onOpenHistory: onOpenHistory ?? () async {},
  onKeyboardGuide: onKeyboardGuide,
  initialMonth: initialMonth,
  onAddNotice: onAddNotice,
);

Future<void> open(
  WidgetTester t,
  FakeReportRepository repo, {
  Widget? page,
  ReportArrivalStore? store,
}) async {
  await t.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: [
        clockProvider.overrideWithValue(repo.now),
        reportRepositoryProvider.overrideWithValue(repo),
        reportArrivalStoreProvider.overrideWithValue(store ?? _MemoryStore()),
      ],
      child: MaterialApp(theme: buildReplyTheme(), home: page ?? screen()),
    ),
  );
  await t.pumpAndSettle();
}

/// 다른 앱에 다녀온 것처럼 만든다.
Future<void> resume(WidgetTester t) async {
  t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
  t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  await t.pumpAndSettle();
}

Future<void> tap(WidgetTester t, Finder target) async {
  await t.ensureVisible(target);
  await t.pumpAndSettle();
  await t.tap(target.hitTestable());
  await t.pumpAndSettle();
}

VoidCallback? arrow(WidgetTester t, String tooltip) => t
    .widget<IconButton>(
      find.ancestor(
        of: find.byTooltip(tooltip),
        matching: find.byType(IconButton),
      ),
    )
    .onPressed;

void phone(WidgetTester t, Size size, {double scale = 1}) {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = size;
  t.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(() {
    t.view.reset();
    t.platformDispatcher.clearTextScaleFactorTestValue();
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadFont);

  testWidgets('390 너비에서 시안의 수치와 배치를 표시한다', (t) async {
    phone(t, const Size(390, 2059));
    await open(t, FakeReportRepository(), page: screen(onAddNotice: (_) {}));
    for (final text in [
      '2026년 11월',
      '38',
      '지난달 +6',
      '지난달 +4',
      '지난달 +2',
      '지난달보다 2건 늘었어요',
      '지난달보다 1건 줄었어요',
      '지난달과 같아요',
      '"음료는 한 번 더 밀봉해서 보내 드려요."',
      '별점 5점, 11월 26일',
      '아이스 음료 얼음 적게',
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    // 상태 바 47을 뺀 시안의 높이.
    double height(Type type) => t.getSize(find.byType(type)).height;
    expect(t.getTopLeft(find.byType(ReportSummaryCard)).dy, closeTo(120, 1));
    expect(height(ReportSummaryCard), closeTo(229, 1));
    expect(height(ReportSituationCard), closeTo(300, 1));
    expect(height(ReportImprovementCard), closeTo(294, 1));
    expect(
      t.getBottomLeft(find.textContaining('AI가 리뷰를')).dy,
      closeTo(2106 - 47 - 48, 3),
    );
    final colors = t
        .widgetList<ReplyCountRow>(find.byType(ReplyCountRow))
        .take(5)
        .map((row) => row.dotColor);
    expect(colors, [
      ReplyColors.main500,
      ReplyColors.warning,
      ReplyColors.gray400,
      ReplyColors.error,
      ReplyColors.gray200,
    ]);
  });

  testWidgets('가장 오래된 리포트의 달부터 지난달까지 리포트가 없는 달도 넘겨 본다', (t) async {
    final guides = <int>[];
    final repo = FakeReportRepository(
      reports: [sampleReport(october), sampleReport(december)],
      now: () => DateTime.utc(2027, 2, 2),
    );
    await open(t, repo, page: screen(onKeyboardGuide: () => guides.add(1)));
    // 지난달 리포트가 없으면 가장 최근 리포트부터 보여 준다.
    expect(find.text('2026년 12월'), findsOneWidget);
    await tap(t, find.byTooltip('다음 달'));
    expect(find.text('2027년 1월'), findsOneWidget);
    expect(find.text('1월 리포트가 없어요'), findsOneWidget);
    expect(arrow(t, '다음 달'), isNull);
    await tap(t, find.byTooltip('이전 달'));
    await tap(t, find.byTooltip('이전 달'));
    expect(find.text('2026년 11월'), findsOneWidget);
    expect(find.textContaining('11월에는 리포트로 보여 줄 답글이 없어요'), findsOneWidget);
    await tap(t, find.text('키보드 설정 가이드 보기'));
    expect(guides, hasLength(1));
    await tap(t, find.byTooltip('이전 달'));
    expect(find.text('2026년 10월'), findsOneWidget);
    expect(find.text('38'), findsOneWidget);
    expect(arrow(t, '이전 달'), isNull);
  });

  testWidgets('도착한 리포트가 없거나 답글을 모두 지운 달이면 리포트가 없다고 알린다', (t) async {
    await open(t, FakeReportRepository(reports: []));
    expect(find.text('11월 리포트가 없어요'), findsOneWidget);
    expect(arrow(t, '이전 달'), isNull);
    expect(arrow(t, '다음 달'), isNull);

    const nothing = ReportCounts(total: 0, praise: 0, needsCheck: 0);
    await open(
      t,
      FakeReportRepository(
        reports: const [
          MonthlyReport(month: november, counts: nothing, situations: {}),
        ],
      ),
    );
    expect(find.text('11월 리포트가 없어요'), findsOneWidget);
    expect(find.byType(ReportSummaryCard), findsNothing);
  });

  testWidgets('없던 리포트가 늦게 도착하면 앱으로 돌아올 때 보여 준다', (t) async {
    final repo = FakeReportRepository(reports: [], now: january);
    await open(t, repo);
    await resume(t);
    expect(find.text('12월 리포트가 없어요'), findsOneWidget);
    // 새로 도착한 리포트가 없으면 보던 달을 다시 받지 않는다.
    expect(repo.requested, [december]);

    repo.reports[december] = sampleReport(december);
    await resume(t);
    expect(find.text('12월 리포트가 없어요'), findsNothing);
    expect(find.text('38'), findsOneWidget);
    expect(repo.read, {december});
  });

  testWidgets('앱으로 돌아와 목록을 다시 받지 못해도 보던 리포트를 그대로 둔다', (t) async {
    final repo = FakeReportRepository();
    await open(t, repo);
    await tap(t, find.byTooltip('이전 달'));

    repo.listFailing = true;
    await resume(t);
    expect(repo.listRequests, 2);
    expect(find.text('2026년 10월'), findsOneWidget);
    expect(find.byType(ReportSummaryCard), findsOneWidget);
    expect(find.text('리포트를 불러오지 못했어요.'), findsNothing);
  });

  testWidgets('볼 수 없는 달로 열면 가장 최근 리포트를 보여 준다', (t) async {
    for (final month in const [YearMonth(2026, 1), YearMonth(2027, 3)]) {
      final repo = FakeReportRepository();
      await open(t, repo, page: screen(initialMonth: month));
      expect(find.text('2026년 11월'), findsOneWidget);
      expect(repo.requested, [november]);
    }
    // 기기 시계가 늦어도 도착한 리포트는 열린다.
    final repo = FakeReportRepository(now: january);
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          clockProvider.overrideWithValue(() => DateTime.utc(2026, 12, 20)),
          reportRepositoryProvider.overrideWithValue(repo),
          reportArrivalStoreProvider.overrideWithValue(_MemoryStore()),
        ],
        child: MaterialApp(theme: buildReplyTheme(), home: screen()),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('2026년 12월'), findsOneWidget);
  });

  testWidgets('빠르게 월을 바꿔도 늦은 응답이 현재 월을 덮지 않는다', (t) async {
    final repo = FakeReportRepository();
    final slow = repo.gates[october] = Completer<void>();
    await open(t, repo);
    await t.tap(find.byTooltip('이전 달'));
    await t.pump();
    expect(find.text('2026년 10월'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('38'), findsNothing);
    await t.tap(find.byTooltip('다음 달'));
    await t.pumpAndSettle();
    slow.complete();
    await t.pumpAndSettle();
    expect(find.text('2026년 11월'), findsOneWidget);
    expect(find.text('38'), findsOneWidget);
    expect(find.text('32'), findsNothing);
  });

  testWidgets('목록이나 그 달의 조회에 실패하면 실패한 것만 다시 시도한다', (t) async {
    final repo = FakeReportRepository()..listFailing = true;
    await open(t, repo);
    expect(find.text('리포트를 불러오지 못했어요.'), findsOneWidget);
    expect(repo.requested, isEmpty);

    repo
      ..listFailing = false
      ..failing.add(november);
    await tap(t, find.text('다시 시도'));
    expect(find.text('리포트를 불러오지 못했어요.'), findsOneWidget);
    await tap(t, find.byTooltip('이전 달'));
    expect(find.text('32'), findsOneWidget);
    await tap(t, find.byTooltip('다음 달'));
    repo.failing.clear();
    final listRequests = repo.listRequests;
    await tap(t, find.text('다시 시도'));
    expect(find.text('38'), findsOneWidget);
    expect(repo.listRequests, listRequests);
  });

  testWidgets('지난달 자료가 없으면 비교하지 않고 0건이면 0건과 비교한다', (t) async {
    const nothing = ReportCounts(total: 0, praise: 0, needsCheck: 0);
    await open(
      t,
      FakeReportRepository(
        reports: [
          sampleReport(october, previous: null),
          sampleReport(november, previous: nothing),
        ],
      ),
    );
    expect(find.text('지난달 +38'), findsOneWidget);
    await tap(t, find.byTooltip('이전 달'));
    expect(find.text('38'), findsOneWidget);
    expect(find.textContaining(RegExp('^지난달')), findsNothing);
  });

  testWidgets('자료가 없는 항목은 제목까지 숨긴다', (t) async {
    await open(
      t,
      FakeReportRepository(
        reports: const [
          MonthlyReport(
            month: november,
            counts: ReportCounts(total: 1, praise: 1, needsCheck: 0),
            situations: {ReportSituation.praise: 1},
          ),
        ],
      ),
      page: screen(onAddNotice: (_) {}),
    );
    expect(find.byType(ReportSummaryCard), findsOneWidget);
    for (final title in ['아쉬운 점 TOP 3', '고쳐볼 점', '받은 칭찬', '자주 나온 요청']) {
      expect(find.text(title), findsNothing, reason: title);
    }
  });

  testWidgets('고쳐볼 점은 공지로 옮길 수 있는 홈에서만 보인다', (t) async {
    final notices = <String>[];
    await open(
      t,
      FakeReportRepository(),
      page: screen(onAddNotice: notices.add),
    );
    await tap(t, find.text('공지에 반영하기'));
    expect(notices, ['음료는 한 번 더 밀봉해서 보내 드려요.']);

    await open(t, FakeReportRepository());
    expect(find.text('고쳐볼 점'), findsNothing);
  });

  testWidgets('리뷰 보기는 그 달의 그 원인만 고른 히스토리를 연다', (t) async {
    final queries = <ReplyQuery>[];
    final closed = Completer<void>();
    await open(
      t,
      FakeReportRepository(),
      page: screen(
        onOpenHistory: () {
          final element = t.element(find.byType(MonthlyReportScreen));
          queries.add(
            ProviderScope.containerOf(element).read(replyQueryProvider),
          );
          return closed.future;
        },
      ),
    );
    await tap(t, find.text('리뷰 보기').first);
    final query = queries.single;
    expect(query.filters, {ReplyFilter.complaint});
    expect(query.cause, ReviewCause.packaging);
    expect(query.period, (
      start: DateTime(2026, 11),
      end: DateTime(2026, 11, 30),
    ));

    // 히스토리를 닫은 뒤 홈에서 다시 열면 전체부터 보여 준다.
    closed.complete();
    await t.pumpAndSettle();
    final element = t.element(find.byType(MonthlyReportScreen));
    final container = ProviderScope.containerOf(element);
    expect(container.read(replyQueryProvider).isUnrestricted, isTrue);
  });

  testWidgets('내용을 보여 준 리포트만 읽은 것으로 남긴다', (t) async {
    final store = _MemoryStore();
    final repo = FakeReportRepository(now: january)..failing.add(december);
    await open(t, repo, store: store);
    expect(repo.read, isEmpty);
    repo.failing.clear();
    await tap(t, find.text('다시 시도'));
    expect(repo.read, {december});
    await tap(t, find.byTooltip('이전 달'));
    expect(repo.read, {december, november});
    expect(store.shown.map((record) => record.$2), {december, november});
  });

  testWidgets('읽음 표시에 실패해도 리포트를 보여 준다', (t) async {
    final repo = FakeReportRepository()..readFailing = true;
    await open(t, repo, store: _MemoryStore()..failing = true);
    expect(find.text('38'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  group('도착 팝업', () {
    Widget home(ValueChanged<YearMonth> onOpen) => ReportArrivalListener(
      onOpenReport: onOpen,
      child: const Scaffold(body: Text('홈')),
    );

    testWidgets('리포트 보기는 해당 월을 전달하고 다시 켜도 나오지 않는다', (t) async {
      final store = _MemoryStore();
      final opened = <YearMonth>[];
      final repo = FakeReportRepository();
      await open(t, repo, store: store, page: home(opened.add));
      expect(find.text('11월 리포트가 도착했어요'), findsOneWidget);
      await tap(t, find.text('리포트 보기'));
      expect(opened, [november]);
      expect(store.shown.single.$2, november);
      // 앱 재시작처럼 상태를 모두 새로 만든다.
      await open(t, repo, store: store, page: home(opened.add));
      expect(find.byType(ReplyDialog), findsNothing);
      // 다음 달 리포트는 새로 알린다.
      await open(
        t,
        FakeReportRepository(now: january),
        store: store,
        page: home(opened.add),
      );
      expect(find.text('12월 리포트가 도착했어요'), findsOneWidget);
    });

    testWidgets('다음에 볼게요는 닫기만 하고 앱으로 돌아와도 반복하지 않는다', (t) async {
      final opened = <YearMonth>[];
      await open(t, FakeReportRepository(), page: home(opened.add));
      await tap(t, find.text('다음에 볼게요'));
      await resume(t);
      expect(find.byType(ReplyDialog), findsNothing);
      expect(opened, isEmpty);
    });

    testWidgets('다른 기기에서 이미 읽은 리포트는 알리지 않는다', (t) async {
      final repo = FakeReportRepository()..read.add(november);
      await open(t, repo, page: home((_) {}));
      expect(find.byType(ReplyDialog), findsNothing);
    });

    testWidgets('리포트가 없거나 조회와 저장에 실패해도 홈을 막지 않는다', (t) async {
      await open(t, FakeReportRepository(reports: []), page: home((_) {}));
      expect(find.byType(ReplyDialog), findsNothing);
      final failing = FakeReportRepository()..listFailing = true;
      await open(t, failing, page: home((_) {}));
      expect(find.byType(ReplyDialog), findsNothing);
      expect(find.text('홈'), findsOneWidget);
      await open(
        t,
        FakeReportRepository(),
        store: _MemoryStore()..failing = true,
        page: home((_) {}),
      );
      await tap(t, find.text('다음에 볼게요'));
      expect(find.text('홈'), findsOneWidget);
      expect(t.takeException(), isNull);
    });
  });

  testWidgets('리포트를 열었던 화면으로 돌아간다', (t) async {
    await open(
      t,
      FakeReportRepository(),
      page: Builder(
        builder: (context) => TextButton(
          onPressed: () => Navigator.push<void>(
            context,
            MaterialPageRoute(
              builder: (_) => screen(onBack: () => Navigator.pop(context)),
            ),
          ),
          child: const Text('진입점'),
        ),
      ),
    );
    await tap(t, find.text('진입점'));
    await tap(t, find.byTooltip('이전 달'));
    await t.tap(find.byTooltip('뒤로가기'));
    await t.pumpAndSettle();
    expect(find.text('진입점'), findsOneWidget);
    expect(find.byType(MonthlyReportScreen), findsNothing);
  });

  for (final scale in [1.0, 2.0]) {
    testWidgets('320×568, 글자 $scale배, 긴 한글에서 끝까지 스크롤한다', (t) async {
      phone(t, const Size(320, 568), scale: scale);
      const long = '작은 화면에서 줄바꿈을 확인하는 아주 긴 합성 예시 문구';
      final report = MonthlyReport(
        month: november,
        summary: long * 3,
        counts: const ReportCounts(
          total: 99999,
          praise: 88888,
          needsCheck: 11111,
        ),
        previousCounts: const ReportCounts(
          total: 1,
          praise: 1,
          needsCheck: 99999,
        ),
        situations: {
          for (final situation in ReportSituation.values) situation: 99999,
        },
        topIssues: const [
          ReportIssue(
            cause: ReviewCause.missing,
            count: 99999,
            previousCount: 1,
          ),
        ],
        improvement: const ReportImprovement(
          headline: long,
          evidence: long,
          suggestedNotice: long,
        ),
        menuReactions: const [MenuReaction(menu: long, good: 99999, bad: 9999)],
        praiseQuotes: [
          for (final id in ['1', '2'])
            PraiseQuote(
              replyId: id,
              review: long * 3,
              createdAt: DateTime.utc(2026, 11, 10),
              rating: 5,
            ),
        ],
        requests: const [ReportRequest(label: long, count: 99999)],
      );
      await open(
        t,
        FakeReportRepository(reports: [report]),
        page: screen(onAddNotice: (_) {}),
      );
      expect(t.takeException(), isNull);
      final footer = find.textContaining('AI가 리뷰를');
      await t.scrollUntilVisible(
        footer,
        300,
        scrollable: find.byType(Scrollable).first,
        maxScrolls: 100,
      );
      expect(t.getBottomLeft(footer).dy, lessThanOrEqualTo(568));
      expect(t.takeException(), isNull);
    });
  }
}
