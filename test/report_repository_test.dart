import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reply/data/repositories/mock_reply_repository.dart';
import 'package:reply/data/repositories/mock_report_repository.dart';
import 'package:reply/data/repositories/report_repository.dart';
import 'package:reply/data/repositories/sample_replies.dart';
import 'package:reply/data/repositories/sample_replies_provider.dart';
import 'package:reply/domain/models/monthly_report.dart';
import 'package:reply/domain/models/reply_record.dart';
import 'package:reply/ui/report/view_models/report_view_model.dart';

const october = YearMonth(2026, 10);
const november = YearMonth(2026, 11);
const december = YearMonth(2026, 12);
const text = (summary: '합성 요약', improvement: null);

MockReportEntry entry(
  String id,
  DateTime createdAt, {
  bool quoted = false,
  List<String> issues = const [],
}) => MockReportEntry(
  ReplyRecord(
    id: id,
    createdAt: createdAt,
    situation: issues.isEmpty
        ? ReviewSituation.praise
        : ReviewSituation.complaint,
    review: '$id 리뷰',
    reply: '$id 답글',
  ),
  quoted: quoted,
  issues: issues,
);

MockReportRepository reports(
  List<MockReportEntry> entries, {
  required DateTime Function() now,
  Map<YearMonth, MockReportText> texts = const {},
  MockReplyRepository? replies,
}) => MockReportRepository(
  replies:
      replies ??
      MockReplyRepository(records: [for (final item in entries) item.record]),
  entries: entries,
  texts: texts,
  now: now,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // 한국 시간 2027년 1월 5일.
  DateTime january() => DateTime.utc(2027, 1, 5);

  test('11월 기록을 지우면 11월과 12월 비교, 인용을 함께 다시 계산한다', () async {
    final entries = [
      entry('oct', DateTime.utc(2026, 10, 10)),
      entry('nov-1', DateTime.utc(2026, 11, 10), quoted: true),
      entry('nov-2', DateTime.utc(2026, 11, 11)),
      entry('nov-3', DateTime.utc(2026, 11, 12)),
      entry('dec-1', DateTime.utc(2026, 12, 10)),
      entry('dec-2', DateTime.utc(2026, 12, 11)),
    ];
    final replies = MockReplyRepository(
      records: [for (final item in entries) item.record],
    );
    final repo = reports(
      entries,
      replies: replies,
      texts: {
        for (final month in [october, november, december]) month: text,
      },
      now: january,
    );
    Future<(int, int)> counts(YearMonth month) async {
      final report = await repo.fetchReport(month);
      return (report.counts.total, report.previousCounts!.total);
    }

    expect(await counts(november), (3, 1));
    expect(await counts(december), (2, 3));
    expect((await repo.fetchReport(november)).praiseQuotes, hasLength(1));
    expect((await repo.fetchReport(december)).summary, '합성 요약');

    await replies.deleteReply('nov-1');
    expect(await counts(november), (2, 1));
    expect(await counts(december), (2, 2));
    expect((await repo.fetchReport(november)).praiseQuotes, isEmpty);
    // 지운 리뷰가 반영된 AI 문구는 두 달 모두 숨긴다.
    expect((await repo.fetchReport(november)).summary, isNull);
    expect((await repo.fetchReport(december)).summary, isNull);
    expect((await repo.fetchReport(october)).summary, '합성 요약');
  });

  test('기기 시간대와 관계없이 한국 시간 0시에 월을 나눈다', () {
    expect(YearMonth.of(DateTime.utc(2026, 11, 30, 14, 59)), november);
    expect(YearMonth.of(DateTime.utc(2026, 11, 30, 15)), december);
    expect(
      YearMonth.of(DateTime.utc(2026, 12, 31, 15)),
      const YearMonth(2027, 1),
    );
    expect(december.start, DateTime.utc(2026, 11, 30, 15));
  });

  test('연도 경계의 월 이동과 연월 형식을 처리한다', () {
    expect(december.next, const YearMonth(2027, 1));
    expect(const YearMonth(2027, 1).previous, december);
    expect(YearMonth.tryParse('2026-11'), november);
    for (final invalid in ['2026-13', '2026-00', '2026-1', '', '2026-11-01']) {
      expect(YearMonth.tryParse(invalid), isNull, reason: invalid);
    }
  });

  test('진행 중인 달을 뺀 최근 3개월만 제공하고 범위 밖은 거부한다', () async {
    final repo = reports([
      entry('old', DateTime.utc(2026, 1, 10)),
    ], now: january);
    final published = await repo.fetchPublishedReports();
    expect(published.map((report) => report.month), [
      december,
      november,
      october,
    ]);
    expect(published.first.publishedAt, DateTime.utc(2026, 12, 31, 15));
    for (final month in [const YearMonth(2027, 1), const YearMonth(2026, 9)]) {
      await expectLater(
        repo.fetchReport(month),
        throwsA(isA<ReportNotFound>()),
      );
    }
  });

  test('첫 달은 비교 자료가 없고, 기록 없는 다음 달은 0건으로 비교한다', () async {
    final repo = reports([
      entry('oct', DateTime.utc(2026, 10, 10), issues: ['양']),
      entry('dec', DateTime.utc(2026, 12, 10), issues: ['양']),
    ], now: january);
    final first = await repo.fetchReport(october);
    expect(first.previousCounts, isNull);
    expect(first.topIssues.single.previousCount, isNull);
    final empty = await repo.fetchReport(november);
    expect((empty.counts.total, empty.previousCounts!.total), (0, 1));
    final last = await repo.fetchReport(december);
    expect(last.previousCounts!.total, 0);
    expect(last.topIssues.single.previousCount, 0);
  });

  test('기본 목데이터는 시안 수치와 일치한다', () async {
    DateTime now() => DateTime.utc(2026, 12, 20);
    final samples = SampleReplies(now());
    final repo = reports(samples.entries, texts: samples.texts, now: now);
    final report = await repo.fetchReport(november);
    final counts = report.counts;
    final before = report.previousCounts!;
    expect((counts.total, counts.praise, counts.needsCheck), (38, 24, 14));
    expect((before.total, before.praise, before.needsCheck), (32, 20, 12));
    expect(report.situations.values, [24, 8, 4, 2, 0]);
    expect(report.topIssues.map((i) => (i.label, i.count, i.previousCount)), [
      ('포장', 5, 3),
      ('배달, 대기 지연', 4, 5),
      ('양', 3, 3),
    ]);
    expect(report.menuReactions.map((m) => (m.menu, m.good, m.bad)), [
      ('라떼', 9, 1),
      ('초코 쿠키', 6, 0),
      ('치즈 케이크', 4, 2),
    ]);
    expect(
      report.praiseQuotes.map((quote) => toKoreaTime(quote.createdAt).day),
      [26, 14],
    );
    expect(report.requests.map((request) => request.count), [3, 2, 1]);
    expect(report.improvement!.suggestedNotice.length, lessThanOrEqualTo(40));
  });

  test('인용한 칭찬에는 원문에 나온 메뉴만 연결한다', () {
    final quoted = SampleReplies(DateTime.utc(2026, 12, 20)).entries
        .where((entry) => entry.quoted);
    expect(quoted, hasLength(4));
    for (final entry in quoted) {
      for (final (menu, word) in [
        ('라떼', '라떼'),
        ('초코 쿠키', '쿠키'),
        ('치즈 케이크', '케이크'),
      ]) {
        expect(
          entry.goodMenus.contains(menu),
          entry.record.review!.contains(word),
          reason: '${entry.record.review} $menu',
        );
      }
    }
  });

  test('월초에 최근 예시가 지난달로 넘어가도 문구의 건수가 집계와 같다', () async {
    // 한국 시간 2027년 1월 1일 09:00. 연도와 월이 함께 바뀐 직후다.
    DateTime now() => DateTime.utc(2027);
    final samples = SampleReplies(now());
    final repo = reports(samples.entries, texts: samples.texts, now: now);
    final report = await repo.fetchReport(december);
    // 어제와 그제의 예시 3건이 더해지고 오늘 만든 1건은 빠진다.
    expect((report.counts.total, report.previousCounts!.total), (41, 32));
    final packaging = report.topIssues.first;
    expect((packaging.count, packaging.previousCount), (6, 3));
    expect(report.improvement!.headline, contains('3건 늘었어요'));
  });

  test('도착 배너는 발행 직후부터 7일 동안만 제공한다', () async {
    Future<YearMonth?> banner(DateTime now) async {
      final container = ProviderContainer.test(
        overrides: [
          clockProvider.overrideWithValue(() => now),
          reportRepositoryProvider.overrideWithValue(
            reports([entry('oct', DateTime.utc(2026, 10, 10))], now: () => now),
          ),
        ],
      );
      container.listen(reportBannerProvider, (_, _) {});
      return container.read(reportBannerProvider.future);
    }

    final published = december.start;
    const second = Duration(seconds: 1);
    expect(await banner(published), november);
    expect(await banner(published.add(reportBannerPeriod - second)), november);
    expect(await banner(published.add(reportBannerPeriod)), isNull);
    // 첫 달이 끝나기 전에는 도착한 리포트가 없다.
    expect(await banner(november.start.subtract(second)), isNull);
  });
}
