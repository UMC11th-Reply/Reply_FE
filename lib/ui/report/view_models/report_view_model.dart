import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/clock.dart';
import '../../../data/repositories/api_report_repository.dart';
import '../../../data/repositories/report_repository.dart';
import '../../../data/services/api_client.dart';
import '../../../data/services/report_arrival_store.dart';
import '../../../domain/models/monthly_report.dart';
import '../../core/app_resume.dart';
import '../../history/reply_history_view_model.dart';

final reportRepositoryProvider = Provider<ReportRepository>(
  (ref) => ApiReportRepository(ref.watch(apiClientProvider)),
);

/// 로그인과 가게 선택이 연결되기 전까지 쓰는 임시 값.
final reportArrivalScopeProvider = Provider<ReportArrivalScope>(
  (ref) => (userId: 'sample-user', storeId: 'sample-store'),
);

final reportArrivalStoreProvider = Provider<ReportArrivalStore>(
  (ref) => LocalReportArrivalStore(),
);

/// [deadline]이 되거나 앱으로 돌아오면 [ref]의 값을 다시 계산한다.
/// 백그라운드에서는 타이머가 멈출 수 있어 복귀할 때도 확인한다.
void _recheckAt(Ref ref, DateTime deadline) {
  ref.watch(appResumeProvider);
  final timer = Timer(
    deadline.difference(ref.read(clockProvider)()),
    ref.invalidateSelf,
  );
  ref.onDispose(timer.cancel);
}

/// 한국 시간 기준 이번 달.
final reportMonthProvider = Provider.autoDispose<YearMonth>((ref) {
  final month = YearMonth.of(ref.watch(clockProvider)());
  _recheckAt(ref, month.next.start);
  return month;
});

/// 리포트는 1일 0시보다 늦게 만들어질 수 있어 앱으로 돌아올 때마다 다시 받는다.
final publishedReportsProvider = FutureProvider.autoDispose((ref) {
  ref
    ..watch(reportMonthProvider)
    ..watch(appResumeProvider);
  return ref.watch(reportRepositoryProvider).fetchPublishedReports();
}, retry: (_, _) => null);

/// 응답을 월별로 따로 보관하므로 늦은 응답이 다른 월의 화면을 덮지 않는다.
final monthlyReportProvider = FutureProvider.autoDispose
    .family<MonthlyReport, YearMonth>((ref, month) {
      ref
        ..watch(replyRevisionProvider)
        // 리포트가 없던 달이 목록에 새로 나오면 다시 받는다.
        ..watch(
          publishedReportsProvider.select(
            (reports) =>
                reports.value?.any((report) => report.month == month) ?? false,
          ),
        );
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
  final expiresAt = latest.publishedAt.add(reportBannerPeriod);
  if (now().isBefore(latest.publishedAt) || !now().isBefore(expiresAt)) {
    return null;
  }
  _recheckAt(ref, expiresAt);
  return latest.month;
}, retry: (_, _) => null);

final reportArrivalProvider = Provider(ReportArrival.new);

class ReportArrival {
  const ReportArrival(this._ref);
  final Ref _ref;

  /// 아직 읽지 않았고 팝업으로 알리지도 않은 최신 리포트의 월.
  Future<YearMonth?> pending() async {
    // 홈 배너, 상세 화면과 같은 목록을 쓴다.
    final subscription = _ref.listen(
      publishedReportsProvider.future,
      (_, _) {},
    );
    final List<PublishedReport> reports;
    try {
      reports = await subscription.read();
    } finally {
      subscription.close();
    }
    final latest = reports.firstOrNull;
    if (latest == null || !latest.isNew) return null;
    final shown = await _ref
        .read(reportArrivalStoreProvider)
        .wasShown(_ref.read(reportArrivalScopeProvider), latest.month);
    return shown ? null : latest.month;
  }

  Future<void> markShown(YearMonth month) => _ref
      .read(reportArrivalStoreProvider)
      .markShown(_ref.read(reportArrivalScopeProvider), month);

  /// 화면에 보여 준 리포트는 읽은 것으로 남기고 도착 팝업도 띄우지 않는다.
  Future<void> markRead(YearMonth month) => Future.wait([
    _ref.read(reportRepositoryProvider).markRead(month),
    markShown(month),
  ]);
}
