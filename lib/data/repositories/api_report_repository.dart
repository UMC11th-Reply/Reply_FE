import 'package:dio/dio.dart';

import '../../domain/models/monthly_report.dart';
import '../../domain/models/reply_record.dart';
import '../services/api_response.dart';
import 'report_repository.dart';

class ApiReportRepository implements ReportRepository {
  /// [_dio]는 로그인 토큰을 붙이는 통신이다.
  const ApiReportRepository(this._dio);

  static const _path = '/api/v1/reports';

  final Dio _dio;

  @override
  Future<List<PublishedReport>> fetchPublishedReports() async => [
    for (final item in (await _dio.getData(_path)).list('items'))
      PublishedReport(
        month: YearMonth.tryParse(item['yearMonth'] as String)!,
        publishedAt: DateTime.parse(item['publishedAt'] as String),
        isNew: item['isNew'] as bool,
      ),
  ];

  @override
  Future<MonthlyReport> fetchReport(YearMonth month) async {
    try {
      return _report(month, await _dio.getData('$_path/$month'));
    } on DioException catch (error) {
      if (error.code == 'REPORT_NOT_FOUND') throw const ReportNotFound();
      rethrow;
    }
  }

  @override
  Future<void> markRead(YearMonth month) =>
      _dio.patch<void>('$_path/$month/read');

  static MonthlyReport _report(YearMonth month, Json json) => MonthlyReport(
    month: month,
    summary: json['summary'] as String?,
    counts: _counts(json['counts'] as Json),
    previousCounts: switch (json['previousCounts']) {
      final Json counts => _counts(counts),
      _ => null,
    },
    situations: {
      for (final item in json.list('situations'))
        ?fromCode(ReportSituation.values, item['situation']):
            item['count'] as int,
    },
    topIssues: [
      for (final item in json.list('topIssues'))
        if (fromCode(ReviewCause.values, item['cause']) case final cause?)
          ReportIssue(
            cause: cause,
            count: item['count'] as int,
            previousCount: item['previousCount'] as int?,
          ),
    ],
    improvement: switch (json['improvement']) {
      final Json text => ReportImprovement(
        headline: text['headline'] as String,
        evidence: text['evidence'] as String,
        suggestedNotice: text['suggestedNotice'] as String,
      ),
      _ => null,
    },
    menuReactions: [
      for (final item in json.list('menuReactions'))
        MenuReaction(
          menu: item['menu'] as String,
          good: item['good'] as int,
          bad: item['bad'] as int,
        ),
    ],
    praiseQuotes: [
      for (final item in json.list('praiseQuotes'))
        PraiseQuote(
          replyId: '${item['replyId']}',
          review: item['review'] as String,
          createdAt: DateTime.parse(item['createdAt'] as String),
          rating: item['rating'] as int?,
        ),
    ],
    requests: [
      for (final item in json.list('requests'))
        ReportRequest(
          label: item['label'] as String,
          count: item['count'] as int,
        ),
    ],
  );

  static ReportCounts _counts(Json json) => ReportCounts(
    total: json['total'] as int,
    praise: json['praise'] as int,
    needsCheck: json['needsCheck'] as int,
  );
}
