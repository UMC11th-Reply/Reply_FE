import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/models/reply_usage.dart';
import '../clock.dart';

abstract interface class UsageRepository {
  Future<ReplyUsage> fetch();

  /// 광고를 끝까지 본 보상을 받고, 바뀐 사용량을 돌려준다.
  Future<ReplyUsage> receiveAdReward();
}

/// 서버 연동 전까지 쓰는 목데이터. 앱을 실행하는 동안에만 값을 기억한다.
class MockUsageRepository implements UsageRepository {
  MockUsageRepository(DateTime today) : _usage = _sample(today);

  ReplyUsage _usage;

  static const _sampleCounts = {
    2: 1,
    4: 2,
    7: 3,
    9: 1,
    12: 1,
    15: 2,
    18: 1,
    21: 2,
    22: 1,
  };

  // 오늘보다 뒤의 날짜에는 사용 기록이 생기지 않게 한다.
  static ReplyUsage _sample(DateTime today) => ReplyUsage(
    today: today,
    adCount: adRewardCount,
    dailyCounts: {
      for (final MapEntry(key: day, value: count) in _sampleCounts.entries)
        if (day <= today.day) day: count,
    },
  );

  @override
  Future<ReplyUsage> fetch() async => _usage;

  @override
  Future<ReplyUsage> receiveAdReward() async =>
      _usage = _usage.copyWith(adCount: _usage.adCount + adRewardCount);
}

final usageRepositoryProvider = Provider<UsageRepository>(
  (ref) => MockUsageRepository(ref.read(clockProvider)()),
);
