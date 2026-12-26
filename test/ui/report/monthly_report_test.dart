import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reply/data/repositories/mock_reply_repository.dart';
import 'package:reply/data/repositories/mock_report_repository.dart';
import 'package:reply/data/repositories/report_repository.dart';
import 'package:reply/data/repositories/sample_replies.dart';
import 'package:reply/data/services/report_arrival_store.dart';
import 'package:reply/domain/models/monthly_report.dart';
import 'package:reply/domain/models/reply_record.dart';
import 'package:reply/ui/core/reply_feedback.dart';
import 'package:reply/ui/core/reply_rows.dart';
import 'package:reply/ui/core/reply_theme.dart';
import 'package:reply/ui/core/reply_tokens.dart';
import 'package:reply/ui/report/view_models/report_view_model.dart';
import 'package:reply/ui/report/views/monthly_report_screen.dart';
import 'package:reply/ui/report/widgets/report_arrival_listener.dart';
import 'package:reply/ui/report/widgets/report_sections.dart';

import '../core/widget_support.dart';

const september = YearMonth(2026, 9);
const october = YearMonth(2026, 10);
const november = YearMonth(2026, 11);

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

/// 월별 응답 시점과 실패를 조절하고 요청한 월을 기록한다.
class _ControlledRepository extends MockReportRepository {
  factory _ControlledRepository({
    List<MockReportEntry>? entries,
    Map<YearMonth, MockReportText>? texts,
    DateTime? at,
  }) {
    final now = at ?? DateTime.utc(2026, 12, 20);
    final samples = SampleReplies(now);
    final source = entries ?? samples.entries;
    return _ControlledRepository._(
      replies: MockReplyRepository(
        records: [for (final entry in source) entry.record],
      ),
      entries: source,
      texts: texts ?? samples.texts,
      now: () => now,
    );
  }

  _ControlledRepository._({
    required super.replies,
    required super.entries,
    required super.texts,
    required super.now,
  });

  final gates = <YearMonth, Completer<void>>{};
  final requested = <YearMonth>[];
  final failing = <YearMonth>{};
  bool listFailing = false;

  @override
  Future<List<PublishedReport>> fetchPublishedReports() {
    if (listFailing) return Future.error(StateError('조회 실패'));
    return super.fetchPublishedReports();
  }

  @override
  Future<MonthlyReport> fetchReport(YearMonth month) async {
    requested.add(month);
    await gates[month]?.future;
    if (failing.contains(month)) throw StateError('조회 실패');
    return super.fetchReport(month);
  }
}

MockReportEntry sample(
  String id,
  DateTime createdAt, {
  String text = '예시',
  ReportSituation? situation,
  List<String> labels = const [],
  bool quoted = false,
}) => MockReportEntry(
  ReplyRecord(
    id: id,
    createdAt: createdAt,
    situation: ReplyFilter.praise,
    category: '맛',
    review: text,
    reply: text,
    rating: 5,
  ),
  situation: situation,
  issues: labels,
  goodMenus: labels,
  requests: labels,
  quoted: quoted,
);

Future<void> open(
  WidgetTester t,
  ReportRepository repo, {
  Widget page = const MonthlyReportScreen(onBack: noop),
  ReportArrivalStore? store,
  bool settle = true,
}) async {
  await t.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: [
        reportRepositoryProvider.overrideWithValue(repo),
        reportArrivalStoreProvider.overrideWithValue(store ?? _MemoryStore()),
      ],
      child: MaterialApp(theme: buildReplyTheme(), home: page),
    ),
  );
  settle ? await t.pumpAndSettle() : await t.pump();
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
    await open(
      t,
      _ControlledRepository(),
      page: const MonthlyReportScreen(onBack: noop, showImprovement: true),
    );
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

  testWidgets('조회 범위의 양 끝에서 화살표를 막고 범위 밖을 요청하지 않는다', (t) async {
    final repo = _ControlledRepository(at: DateTime.utc(2027, 2, 2));
    await open(t, repo);
    expect(find.text('2027년 1월'), findsOneWidget);
    expect(arrow(t, '다음 달'), isNull);
    await tap(t, find.byTooltip('이전 달'));
    expect(find.text('2026년 12월'), findsOneWidget);
    await tap(t, find.byTooltip('이전 달'));
    expect(find.text('2026년 11월'), findsOneWidget);
    expect(arrow(t, '이전 달'), isNull);
    await tap(t, find.byTooltip('다음 달'));
    expect(find.text('2026년 12월'), findsOneWidget);
    expect(repo.requested.toSet(), {
      const YearMonth(2027, 1),
      const YearMonth(2026, 12),
      november,
    });
  });

  testWidgets('빠르게 월을 바꿔도 늦은 응답이 현재 월을 덮지 않는다', (t) async {
    final repo = _ControlledRepository();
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

  testWidgets('실패한 월만 다시 시도하고 다른 월로 이동할 수 있다', (t) async {
    final repo = _ControlledRepository()..failing.add(november);
    await open(t, repo);
    expect(find.text('리포트를 불러오지 못했어요.'), findsOneWidget);
    await tap(t, find.byTooltip('이전 달'));
    expect(find.text('32'), findsOneWidget);
    await tap(t, find.byTooltip('다음 달'));
    repo.failing.clear();
    await tap(t, find.text('다시 시도'));
    expect(find.text('38'), findsOneWidget);
  });

  testWidgets('월 목록 조회 실패, 리포트 없음, 조회할 수 없는 월을 구분한다', (t) async {
    final repo = _ControlledRepository()..listFailing = true;
    await open(t, repo);
    expect(find.text('리포트를 불러오지 못했어요.'), findsOneWidget);
    expect(repo.requested, isEmpty);
    repo.listFailing = false;
    await tap(t, find.text('다시 시도'));
    expect(find.text('38'), findsOneWidget);

    await open(t, _ControlledRepository(entries: []));
    expect(find.text('아직 도착한 리포트가 없어요.'), findsOneWidget);
    expect(find.byTooltip('이전 달'), findsNothing);

    final old = _ControlledRepository();
    await open(
      t,
      old,
      page: const MonthlyReportScreen(
        onBack: noop,
        initialMonth: YearMonth(2026, 1),
      ),
    );
    expect(find.textContaining('볼 수 있는 기간이 지났거나'), findsOneWidget);
    expect(old.requested, isEmpty);
    await tap(t, find.text('최신 리포트 보기'));
    expect(find.text('2026년 11월'), findsOneWidget);
    expect(find.text('38'), findsOneWidget);
  });

  testWidgets('비교 자료 없음, 지난달 0건, 이번 달 0건을 다르게 표시한다', (t) async {
    MockReportEntry praise(String id, int month) =>
        sample(id, DateTime.utc(2026, month, 10));
    final repo = _ControlledRepository(
      entries: [praise('a', 9), praise('b', 11)],
      texts: const {},
    );
    await open(t, repo);
    expect(find.text('지난달 +1'), findsNWidgets(2));
    expect(find.text('지난달과 같아요'), findsOneWidget);
    expect(find.text('아쉬운 점 TOP 3'), findsNothing);
    expect(find.text('받은 칭찬'), findsNothing);
    await tap(t, find.byTooltip('이전 달'));
    expect(find.text('이 달에는 답글 단 리뷰가 없어요.'), findsOneWidget);
    expect(find.text('지난달 -1'), findsNWidgets(2));
    expect(find.byType(ReportSituationCard), findsNothing);
    await tap(t, find.byTooltip('이전 달'));
    expect(find.text('2026년 9월'), findsOneWidget);
    expect(find.textContaining('지난달'), findsNothing);
  });

  testWidgets('고쳐볼 점은 홈에서만 보이고 월과 제안 문구를 전달한다', (t) async {
    final calls = <String>[];
    await open(
      t,
      _ControlledRepository(),
      page: MonthlyReportScreen(
        onBack: noop,
        initialMonth: november,
        showImprovement: true,
        onOpenReviews: (month, issue) => calls.add('$month $issue'),
        onAddNotice: calls.add,
      ),
    );
    await tap(t, find.text('리뷰 보기').first);
    await tap(t, find.text('공지 추가하기'));
    expect(calls, ['2026-11 포장', '음료는 한 번 더 밀봉해서 보내 드려요.']);

    await open(t, _ControlledRepository());
    expect(find.text('고쳐볼 점'), findsNothing);
    await tap(t, find.text('리뷰 보기').first);
    expect(find.text('준비 중인 기능이에요.'), findsOneWidget);
  });

  group('도착 팝업', () {
    Widget home(ValueChanged<YearMonth> onOpen) => ReportArrivalListener(
      onOpenReport: onOpen,
      child: const Scaffold(body: Text('홈')),
    );

    testWidgets('리포트 보기는 해당 월을 전달하고 다시 켜도 나오지 않는다', (t) async {
      final store = _MemoryStore();
      final opened = <YearMonth>[];
      final repo = _ControlledRepository();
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
        _ControlledRepository(at: DateTime.utc(2027, 1, 2)),
        store: store,
        page: home(opened.add),
      );
      expect(find.text('12월 리포트가 도착했어요'), findsOneWidget);
    });

    testWidgets('다음에 볼게요는 닫기만 하고 앱으로 돌아와도 반복하지 않는다', (t) async {
      final opened = <YearMonth>[];
      await open(t, _ControlledRepository(), page: home(opened.add));
      await tap(t, find.text('다음에 볼게요'));
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.pumpAndSettle();
      expect(find.byType(ReplyDialog), findsNothing);
      expect(opened, isEmpty);
    });

    testWidgets('리포트가 없거나 조회와 저장에 실패해도 홈을 막지 않는다', (t) async {
      await open(t, _ControlledRepository(entries: []), page: home((_) {}));
      expect(find.byType(ReplyDialog), findsNothing);
      final failing = _ControlledRepository()..listFailing = true;
      await open(t, failing, page: home((_) {}));
      expect(find.byType(ReplyDialog), findsNothing);
      expect(find.text('홈'), findsOneWidget);
      await open(
        t,
        _ControlledRepository(),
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
      _ControlledRepository(),
      page: Builder(
        builder: (context) => TextButton(
          onPressed: () => Navigator.push<void>(
            context,
            MaterialPageRoute(
              builder: (_) =>
                  MonthlyReportScreen(onBack: () => Navigator.pop(context)),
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
      final repo = _ControlledRepository(
        entries: [
          for (var i = 0; i < 120; i++)
            sample(
              '$i',
              DateTime.utc(2026, 11, 10),
              text: long * 3,
              situation: ReportSituation.values[i % 5],
              labels: const [long],
              quoted: i < 2,
            ),
        ],
        texts: {
          november: const (
            summary: long,
            improvement: ReportImprovement(
              headline: long,
              evidence: long,
              suggestedNotice: long,
            ),
          ),
        },
      );
      await open(
        t,
        repo,
        page: const MonthlyReportScreen(onBack: noop, showImprovement: true),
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
