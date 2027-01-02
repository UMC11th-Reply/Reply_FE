import '../../domain/models/monthly_report.dart';

abstract interface class ReportRepository {
  /// 도착한 리포트를 최신순으로 준다. 답글이 없던 달은 리포트가 없어 빠진다.
  Future<List<PublishedReport>> fetchPublishedReports();

  /// 리포트가 없는 달이면 [ReportNotFound]를 던진다.
  Future<MonthlyReport> fetchReport(YearMonth month);

  Future<void> markRead(YearMonth month);
}

class ReportNotFound implements Exception {
  const ReportNotFound();
}
