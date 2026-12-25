import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/repositories/mock_report_repository.dart';
import '../../../data/repositories/report_repository.dart';
import '../../../data/repositories/sample_replies_provider.dart';
import '../../../data/services/report_arrival_store.dart';
import '../../../domain/models/monthly_report.dart';
import '../../history/reply_history_view_model.dart';

final reportRepositoryProvider = Provider<ReportRepository>((ref) {
  final samples = ref.watch(sampleRepliesProvider);
  return MockReportRepository(
    replies: ref.watch(replyRepositoryProvider),
    entries: samples.entries,
    texts: samples.texts,
    now: ref.watch(clockProvider),
  );
});

/// 로그인과 가게 선택이 연결되기 전까지 쓰는 임시 값.
final reportArrivalScopeProvider = Provider<ReportArrivalScope>(
  (ref) => (userId: 'sample-user', storeId: 'sample-store'),
);

final reportArrivalStoreProvider = Provider<ReportArrivalStore>(
  (ref) => LocalReportArrivalStore(),
);

final publishedReportsProvider = FutureProvider.autoDispose(
  (ref) => ref.watch(reportRepositoryProvider).fetchPublishedReports(),
  retry: (_, _) => null,
);

/// 응답을 월별로 따로 보관하므로 늦은 응답이 다른 월의 화면을 덮지 않는다.
final monthlyReportProvider = FutureProvider.autoDispose
    .family<MonthlyReport, YearMonth>((ref, month) {
      ref.watch(replyRevisionProvider);
      return ref.watch(reportRepositoryProvider).fetchReport(month);
    }, retry: (_, _) => null);

const reportBannerPeriod = Duration(days: 7);

/// 홈 도착 배너에 표시할 월. 도착 후 7일이 지났거나 리포트가 없으면 null이다.
final reportBannerProvider = FutureProvider.autoDispose<YearMonth?>((
  ref,
) async {
  final now = ref.watch(clockProvider);
  final reports = await ref.watch(publishedReportsProvider.future);
  if (reports.isEmpty) return null;
  final latest = reports.first;
  final elapsed = now().difference(latest.publishedAt);
  return !elapsed.isNegative && elapsed < reportBannerPeriod
      ? latest.month
      : null;
}, retry: (_, _) => null);

final reportArrivalProvider = Provider(ReportArrival.new);

class ReportArrival {
  const ReportArrival(this._ref);
  final Ref _ref;

  /// 아직 팝업으로 알리지 않은 최신 리포트의 월.
  Future<YearMonth?> pending() async {
    final reports = await _ref
        .read(reportRepositoryProvider)
        .fetchPublishedReports();
    if (reports.isEmpty) return null;
    final latest = reports.first.month;
    final shown = await _ref
        .read(reportArrivalStoreProvider)
        .wasShown(_ref.read(reportArrivalScopeProvider), latest);
    return shown ? null : latest;
  }

  Future<void> markShown(YearMonth month) => _ref
      .read(reportArrivalStoreProvider)
      .markShown(_ref.read(reportArrivalScopeProvider), month);
}
