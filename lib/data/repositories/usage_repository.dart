import 'package:flutter/material.dart';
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
  MockUsageRepository(this._clock) : _usage = _sample(_clock());

  final DateTime Function() _clock;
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

  // 달이 바뀌면 사용 기록과 광고로 받은 답글을 비우고 새로 시작한다.
  ReplyUsage _current() {
    final today = _clock();
    final isSameMonth = DateUtils.isSameMonth(today, _usage.today);
    return _usage = isSameMonth
        ? _usage.copyWith(today: today)
        : ReplyUsage(today: today);
  }

  @override
  Future<ReplyUsage> fetch() async => _current();

  @override
  Future<ReplyUsage> receiveAdReward() async {
    final usage = _current();
    return _usage = usage.copyWith(adCount: usage.adCount + adRewardCount);
  }
}

final usageRepositoryProvider = Provider<UsageRepository>(
  (ref) => MockUsageRepository(ref.read(clockProvider)),
);
