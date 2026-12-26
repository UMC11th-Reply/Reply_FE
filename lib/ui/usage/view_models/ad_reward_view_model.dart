import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';

import '../../../data/services/reward_ad_service.dart';
import 'usage_view_model.dart';

enum AdRewardStatus {
  idle,
  loading,
  dismissed,
  adFailed,

  /// 광고는 끝까지 봤지만 답글을 받지 못했다.
  rewardFailed,
}

class AdRewardViewModel extends Notifier<AdRewardStatus> {
  KeepAliveLink? _unpaid;

  @override
  AdRewardStatus build() => AdRewardStatus.idle;

  /// 광고를 끝까지 보고 답글을 받았으면 true를 돌려준다.
  ///
  /// 이미 본 광고의 보상을 받지 못한 상태면 광고 없이 보상만 다시 받는다.
  Future<bool> watchAd() async {
    if (state == AdRewardStatus.loading) return false;
    final alreadyWatched = state == AdRewardStatus.rewardFailed;
    state = AdRewardStatus.loading;
    // 못 받은 답글이 있으면 팝업을 닫았다 열어도 광고 없이 받을 수 있게 남겨 둔다.
    _unpaid ??= ref.keepAlive();
    final next = await _run(alreadyWatched: alreadyWatched);
    if (ref.mounted) state = next;
    if (next != AdRewardStatus.rewardFailed) {
      _unpaid?.close();
      _unpaid = null;
    }
    return next == AdRewardStatus.idle;
  }

  Future<AdRewardStatus> _run({required bool alreadyWatched}) async {
    final usage = ref.read(usageViewModelProvider.notifier);
    if (!alreadyWatched) {
      try {
        final result = await ref.read(rewardAdServiceProvider).show();
        if (result == RewardAdResult.dismissed) return AdRewardStatus.dismissed;
        if (result == RewardAdResult.failed) return AdRewardStatus.adFailed;
      } catch (_) {
        return AdRewardStatus.adFailed;
      }
    }
    try {
      await usage.receiveAdReward();
      return AdRewardStatus.idle;
    } catch (_) {
      return AdRewardStatus.rewardFailed;
    }
  }
}

final adRewardViewModelProvider =
    NotifierProvider.autoDispose<AdRewardViewModel, AdRewardStatus>(
      AdRewardViewModel.new,
    );
