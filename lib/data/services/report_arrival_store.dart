import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/models/monthly_report.dart';

typedef ReportArrivalScope = ({String userId, String storeId});

/// 리포트 도착 팝업을 보여 준 기록을 사용자, 가게, 연월별로 기기에 남긴다.
abstract interface class ReportArrivalStore {
  Future<bool> wasShown(ReportArrivalScope scope, YearMonth month);
  Future<void> markShown(ReportArrivalScope scope, YearMonth month);
}

class LocalReportArrivalStore implements ReportArrivalStore {
  final _preferences = SharedPreferencesAsync();

  // ID에 구분자가 들어 있어도 다른 사용자나 가게의 키와 겹치지 않게 한다.
  static String _key(ReportArrivalScope scope, YearMonth month) => [
    'report_arrival',
    Uri.encodeComponent(scope.userId),
    Uri.encodeComponent(scope.storeId),
    '$month',
  ].join('/');

  @override
  Future<bool> wasShown(ReportArrivalScope scope, YearMonth month) async =>
      await _preferences.getBool(_key(scope, month)) ?? false;

  @override
  Future<void> markShown(ReportArrivalScope scope, YearMonth month) =>
      _preferences.setBool(_key(scope, month), true);
}
