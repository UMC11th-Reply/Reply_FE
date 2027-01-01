import 'dart:async';

import 'package:reply/data/repositories/report_repository.dart';
import 'package:reply/domain/models/monthly_report.dart';
import 'package:reply/domain/models/reply_record.dart';

const october = YearMonth(2026, 10);
const november = YearMonth(2026, 11);
const december = YearMonth(2026, 12);

/// 기본값은 시안(13:13252)의 수치와 문구다.
MonthlyReport sampleReport(
  YearMonth month, {
  int praise = 24,
  ReportCounts? previous = const ReportCounts(
    total: 32,
    praise: 20,
    needsCheck: 12,
  ),
}) => MonthlyReport(
  month: month,
  summary: '라떼 칭찬이 꾸준히 많았어요.\n포장 이야기는 지난달보다 늘었어요.',
  counts: ReportCounts(total: praise + 14, praise: praise, needsCheck: 14),
  previousCounts: previous,
  situations: {
    ReportSituation.praise: praise,
    ReportSituation.complaint: 8,
    ReportSituation.request: 4,
    ReportSituation.severe: 2,
    ReportSituation.malicious: 0,
  },
  topIssues: [
    for (final (cause, count, before) in const [
      (ReviewCause.packaging, 5, 3),
      (ReviewCause.delivery, 4, 5),
      (ReviewCause.quantity, 3, 3),
    ])
      ReportIssue(
        cause: cause,
        count: count,
        previousCount: previous == null ? null : before,
      ),
  ],
  improvement: const ReportImprovement(
    headline: '포장 이야기가 지난달보다 2건 늘었어요.',
    evidence: "'음료가 새서 왔어요' 같은 리뷰가 많았어요.",
    suggestedNotice: '음료는 한 번 더 밀봉해서 보내 드려요.',
  ),
  menuReactions: const [
    MenuReaction(menu: '라떼', good: 9, bad: 1),
    MenuReaction(menu: '초코 쿠키', good: 6, bad: 0),
    MenuReaction(menu: '치즈 케이크', good: 4, bad: 2),
  ],
  praiseQuotes: [
    for (final (day, review) in const [
      (26, '라떼가 진하고 쿠키도 너무 맛있었어요!'),
      (14, '포장이 깔끔하고 케이크가 촉촉해요. 또 시킬게요.'),
    ])
      PraiseQuote(
        replyId: '$day',
        review: review,
        createdAt: DateTime.utc(month.year, month.month, day, 3),
        rating: 5,
      ),
  ],
  requests: const [
    ReportRequest(label: '아이스 음료 얼음 적게', count: 3),
    ReportRequest(label: '포크 넣어 주세요', count: 2),
    ReportRequest(label: '빨대는 빼 주세요', count: 1),
  ],
);

/// 다음 달 1일 0시에 도착하는 리포트. 응답 시점과 실패를 조절하고 요청을 기록한다.
class FakeReportRepository implements ReportRepository {
  FakeReportRepository({
    Iterable<MonthlyReport>? reports,
    DateTime Function()? now,
  }) : reports = {
         for (final report
             in reports ??
                 [
                   sampleReport(october, praise: 18, previous: null),
                   sampleReport(november),
                   sampleReport(december, praise: 27),
                 ])
           report.month: report,
       },
       now = now ?? (() => DateTime.utc(2026, 12, 20));

  final Map<YearMonth, MonthlyReport> reports;
  final DateTime Function() now;
  final gates = <YearMonth, Completer<void>>{};
  final requested = <YearMonth>[];
  final failing = <YearMonth>{};
  final read = <YearMonth>{};
  bool listFailing = false;
  bool readFailing = false;
  int listRequests = 0;

  bool _arrived(YearMonth month) => !month.next.start.isAfter(now());

  @override
  Future<List<PublishedReport>> fetchPublishedReports() async {
    listRequests++;
    if (listFailing) throw StateError('조회 실패');
    return [
      for (final month
          in reports.keys.where(_arrived).toList()
            ..sort((a, b) => b.compareTo(a)))
        PublishedReport(
          month: month,
          publishedAt: month.next.start,
          isNew: !read.contains(month),
        ),
    ];
  }

  @override
  Future<MonthlyReport> fetchReport(YearMonth month) async {
    requested.add(month);
    await gates[month]?.future;
    if (failing.contains(month)) throw StateError('조회 실패');
    final report = _arrived(month) ? reports[month] : null;
    return report ?? (throw const ReportNotFound());
  }

  @override
  Future<void> markRead(YearMonth month) async {
    if (readFailing) throw StateError('읽음 표시 실패');
    read.add(month);
  }
}
