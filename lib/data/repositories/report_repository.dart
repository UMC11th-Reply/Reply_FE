import '../../domain/models/monthly_report.dart';

abstract interface class ReportRepository {
  /// 조회할 수 있는 최근 3개월을 최신순으로 제공한다. 없으면 빈 목록이다.
  Future<List<PublishedReport>> fetchPublishedReports();

  /// 발행되지 않았거나 조회 범위를 벗어난 월이면 [ReportNotFound]를 던진다.
  Future<MonthlyReport> fetchReport(YearMonth month);
}

class ReportNotFound implements Exception {
  const ReportNotFound();
}
