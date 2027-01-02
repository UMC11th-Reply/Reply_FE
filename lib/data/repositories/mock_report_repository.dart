import '../../domain/models/monthly_report.dart';
import '../../domain/models/reply_record.dart';
import 'mock_reply_repository.dart';
import 'report_repository.dart';

/// 답글 기록 1건과 그 기록에 연결된 합성 분석 결과. 실제 AI 분석이 아니다.
class MockReportEntry {
  const MockReportEntry(
    this.record, {
    this.situation,
    this.issues = const [],
    this.goodMenus = const [],
    this.badMenus = const [],
    this.requests = const [],
    this.quoted = false,
  });

  final ReplyRecord record;

  /// null이면 기록의 상황을 따른다. 히스토리 필터에 없는 '악성'에만 지정한다.
  final ReportSituation? situation;
  final List<String> issues;
  final List<String> goodMenus;
  final List<String> badMenus;
  final List<String> requests;
  final bool quoted;

  YearMonth get month => YearMonth.of(record.createdAt);

  ReportSituation get reportSituation =>
      situation ??
      switch (record.situation) {
        ReviewSituation.praise => ReportSituation.praise,
        ReviewSituation.request => ReportSituation.request,
        ReviewSituation.severe => ReportSituation.severe,
        _ => ReportSituation.complaint,
      };
}

typedef MockReportText = ({String summary, ReportImprovement? improvement});

/// 답글 저장소에 남은 기록을 직접 세어 히스토리와 월별 수치가 어긋나지 않게 한다.
class MockReportRepository implements ReportRepository {
  MockReportRepository({
    required this.replies,
    required this.entries,
    this.texts = const {},
    this.now = DateTime.now,
  });

  static const visibleMonths = 3;

  final MockReplyRepository replies;

  /// 삭제 전 원본. 분석 결과를 찾고 처음 이용한 달과 삭제 여부를 확인할 때 쓴다.
  final List<MockReportEntry> entries;
  final Map<YearMonth, MockReportText> texts;
  final DateTime Function() now;

  // 기록을 지워도 처음 이용한 달은 바뀌지 않도록 원본을 기준으로 삼는다.
  YearMonth? get _firstMonth => entries.isEmpty
      ? null
      : entries
            .map((entry) => entry.month)
            .reduce((a, b) => a.compareTo(b) <= 0 ? a : b);

  @override
  Future<List<PublishedReport>> fetchPublishedReports() async {
    final first = _firstMonth;
    if (first == null) return const [];
    var month = YearMonth.of(now()).previous;
    final result = <PublishedReport>[];
    while (result.length < visibleMonths && month.compareTo(first) >= 0) {
      result.add(PublishedReport(month: month, publishedAt: month.next.start));
      month = month.previous;
    }
    return List.unmodifiable(result);
  }

  @override
  Future<MonthlyReport> fetchReport(YearMonth month) async {
    final published = await fetchPublishedReports();
    if (!published.any((report) => report.month == month)) {
      throw const ReportNotFound();
    }
    // 최근 3건이나 검색 결과가 아니라 남아 있는 전체 기록을 센다.
    final records = replies.records;
    final alive = {for (final record in records) record.id};
    final analyses = {for (final entry in entries) entry.record.id: entry};
    List<MockReportEntry> entriesOf(YearMonth target) => [
      for (final record in records)
        if (YearMonth.of(record.createdAt) == target)
          analyses[record.id] ?? MockReportEntry(record),
    ];

    final current = entriesOf(month);
    final previous = month.previous.compareTo(_firstMonth!) >= 0
        ? entriesOf(month.previous)
        : null;
    // 이번 달과 지난달 기록이 지워지면 저장된 AI 문구가 내용과 어긋날 수 있다.
    final stale = entries.any(
      (entry) =>
          (entry.month == month || entry.month == month.previous) &&
          !alive.contains(entry.record.id),
    );
    final text = stale ? null : texts[month];

    final issues = _tally(current.expand((entry) => entry.issues));
    final previousIssues = previous == null
        ? null
        : _tally(previous.expand((entry) => entry.issues));
    final good = _tally(current.expand((entry) => entry.goodMenus));
    final bad = _tally(current.expand((entry) => entry.badMenus));
    final requests = _tally(current.expand((entry) => entry.requests));
    final quotes = current.where((entry) => entry.quoted).toList()
      ..sort((a, b) => b.record.createdAt.compareTo(a.record.createdAt));

    return MonthlyReport(
      month: month,
      summary: text?.summary,
      improvement: text?.improvement,
      counts: _counts(current),
      previousCounts: previous == null ? null : _counts(previous),
      situations: {
        for (final situation in ReportSituation.values)
          situation: current
              .where((entry) => entry.reportSituation == situation)
              .length,
      },
      topIssues: [
        for (final MapEntry(:key, :value) in _ranked(issues).take(3))
          ReportIssue(
            label: key,
            count: value,
            previousCount: previousIssues == null
                ? null
                : previousIssues[key] ?? 0,
          ),
      ],
      menuReactions: [
        for (final MapEntry(:key) in _ranked({
          for (final menu in {...good.keys, ...bad.keys}) menu: good[menu] ?? 0,
        }).take(3))
          MenuReaction(menu: key, good: good[key] ?? 0, bad: bad[key] ?? 0),
      ],
      praiseQuotes: [
        for (final entry in quotes.take(2))
          PraiseQuote(
            replyId: entry.record.id,
            review: entry.record.review ?? '',
            createdAt: entry.record.createdAt,
            rating: entry.record.rating,
          ),
      ],
      requests: [
        for (final MapEntry(:key, :value) in _ranked(requests).take(3))
          ReportRequest(label: key, count: value),
      ],
    );
  }

  static ReportCounts _counts(List<MockReportEntry> entries) {
    final praise = entries
        .where((entry) => entry.reportSituation == ReportSituation.praise)
        .length;
    // 확인 필요는 시안 수치에 맞춰 칭찬이 아닌 리뷰 전체로 가정한다.
    return ReportCounts(
      total: entries.length,
      praise: praise,
      needsCheck: entries.length - praise,
    );
  }

  static Map<String, int> _tally(Iterable<String> labels) {
    final result = <String, int>{};
    for (final label in labels) {
      result[label] = (result[label] ?? 0) + 1;
    }
    return result;
  }

  static List<MapEntry<String, int>> _ranked(Map<String, int> counts) =>
      counts.entries.toList()..sort((a, b) {
        final byCount = b.value.compareTo(a.value);
        return byCount != 0 ? byCount : a.key.compareTo(b.key);
      });
}
