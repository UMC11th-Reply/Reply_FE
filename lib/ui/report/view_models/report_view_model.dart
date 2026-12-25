import 'dart:async';

import 'package:flutter/widgets.dart' show AppLifecycleListener;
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

/// 앱으로 돌아올 때마다 바뀐다.
final _resumeProvider = NotifierProvider<_Resume, int>(_Resume.new);

class _Resume extends Notifier<int> {
  @override
  int build() {
    final lifecycle = AppLifecycleListener(onResume: () => state++);
    ref.onDispose(lifecycle.dispose);
    return 0;
  }
}

/// [deadline]이 되거나 앱으로 돌아오면 [ref]의 값을 다시 계산한다.
/// 백그라운드에서는 타이머가 멈출 수 있어 복귀할 때도 확인한다.
void _recheckAt(Ref ref, DateTime deadline) {
  ref.watch(_resumeProvider);
  final timer = Timer(
    deadline.difference(ref.read(clockProvider)()),
    ref.invalidateSelf,
  );
  ref.onDispose(timer.cancel);
}

/// 한국 시간 기준 이번 달. 값이 바뀔 때만 리포트 목록을 다시 조회한다.
final reportMonthProvider = Provider.autoDispose<YearMonth>((ref) {
  final month = YearMonth.of(ref.watch(clockProvider)());
  _recheckAt(ref, month.next.start);
  return month;
});

final publishedReportsProvider = FutureProvider.autoDispose((ref) {
  ref.watch(reportMonthProvider);
  return ref.watch(reportRepositoryProvider).fetchPublishedReports();
}, retry: (_, _) => null);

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

  /// 앱으로 돌아왔을 때 앞선 조회가 실패했으면 목록을 새로 받는다.
  void retryFailed() {
    if (_ref.read(publishedReportsProvider).hasError) {
      _ref.invalidate(publishedReportsProvider);
    }
  }

  /// 아직 팝업으로 알리지 않은 최신 리포트의 월.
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
