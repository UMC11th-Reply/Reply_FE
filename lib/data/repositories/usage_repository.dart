import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/models/reply_usage.dart';
import '../clock.dart';
import '../services/api_client.dart';
import 'api_usage_repository.dart';

abstract interface class UsageRepository {
  Future<ReplyUsage> fetch();

  /// 광고 보상이 들어올 때까지 확인하고, 바뀐 사용량을 돌려준다.
  ///
  /// [before]는 광고를 보기 전의 사용량이다. 보상이 들어오지 않으면 예외를 던진다.
  Future<ReplyUsage> receiveAdReward(ReplyUsage before);
}

class AdRewardNotReceived implements Exception {
  const AdRewardNotReceived();
}

final usageRepositoryProvider = Provider<UsageRepository>(
  (ref) => ApiUsageRepository(
    ref.watch(apiClientProvider),
    ref.watch(clockProvider),
  ),
);
