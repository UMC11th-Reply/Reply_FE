import 'package:dio/dio.dart';

import '../../domain/models/reply_usage.dart';
import '../services/api_response.dart';
import 'usage_repository.dart';

class ApiUsageRepository implements UsageRepository {
  /// [_dio]는 로그인 토큰을 붙이는 통신이다.
  const ApiUsageRepository(
    this._dio,
    this._clock, {
    this.rewardDelays = const [
      Duration.zero,
      Duration(seconds: 1),
      Duration(seconds: 2),
      Duration(seconds: 4),
    ],
  });

  final Dio _dio;
  final DateTime Function() _clock;

  /// 광고 보상을 확인하기 전에 차례로 기다리는 시간.
  final List<Duration> rewardDelays;

  @override
  Future<ReplyUsage> fetch() async {
    final data = await _dio.getData('/api/v1/usages/me');
    return ReplyUsage(
      today: _todayIn(data['yearMonth'] as String),
      baseCount: data['baseCount'] as int,
      adCount: data['adCount'] as int,
      usedCount: data['usedCount'] as int,
      dailyCounts: {
        for (final item in data.list('dailyCounts'))
          DateTime.parse(item['date'] as String).day: item['count'] as int,
      },
    );
  }

  /// 보상은 광고사가 서버에 알려서 들어오므로, 간격을 늘려 가며 몇 번 확인한다.
  @override
  Future<ReplyUsage> receiveAdReward(ReplyUsage before) async {
    for (final (index, delay) in rewardDelays.indexed) {
      await Future<void>.delayed(delay);
      final ReplyUsage usage;
      try {
        usage = await fetch();
      } on DioException {
        // 광고가 닫힐 때 연결이 잠시 끊겼을 수 있어 마지막까지 확인한다.
        if (index == rewardDelays.length - 1) rethrow;
        continue;
      }
      // 광고를 보는 사이에 달이 바뀌었으면 광고로 받은 횟수를 0부터 다시 센다.
      final previous = usage.today.month == before.today.month
          ? before.adCount
          : 0;
      if (usage.adCount > previous) return usage;
    }
    throw const AdRewardNotReceived();
  }

  /// 기기의 날짜가 서버의 달과 다르면 서버의 달에 맞춘다.
  DateTime _todayIn(String yearMonth) {
    final today = _clock();
    final month = DateTime.parse('$yearMonth-01');
    final next = DateTime(month.year, month.month + 1);
    if (today.isBefore(month)) return month;
    return today.isBefore(next)
        ? today
        : DateTime(month.year, month.month + 1, 0);
  }
}
