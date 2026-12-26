import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';

import '../../../data/services/reward_ad_service.dart';
import 'usage_view_model.dart';

enum AdRewardStatus {
  idle,
  loading,

  /// 광고는 끝까지 봤지만 답글을 받지 못했다.
  rewardFailed,
}

class AdRewardViewModel extends Notifier<AdRewardStatus> {
  KeepAliveLink? _unpaid;

  @override
  AdRewardStatus build() => AdRewardStatus.idle;

  /// 광고를 끝까지 보고 답글을 받았으면 true를 돌려준다.
  ///
  /// 광고를 중간에 닫거나 불러오지 못하면 아무 안내 없이 처음 상태로 돌아간다.
  /// 이미 본 광고의 보상을 받지 못한 상태면 광고 없이 보상만 다시 받는다.
  Future<bool> watchAd() async {
    if (state == AdRewardStatus.loading) return false;
    final alreadyWatched = state == AdRewardStatus.rewardFailed;
    state = AdRewardStatus.loading;
    // 못 받은 답글이 있으면 팝업을 닫았다 열어도 광고 없이 받을 수 있게 남겨 둔다.
    _unpaid ??= ref.keepAlive();
    final watched = alreadyWatched || await _showAd();
    final rewarded = watched && await _receiveReward();
    final isUnpaid = watched && !rewarded;
    if (ref.mounted) {
      state = isUnpaid ? AdRewardStatus.rewardFailed : AdRewardStatus.idle;
    }
    if (!isUnpaid) {
      _unpaid?.close();
      _unpaid = null;
    }
    return rewarded;
  }

  Future<bool> _showAd() async {
    try {
      final result = await ref.read(rewardAdServiceProvider).show();
      return result == RewardAdResult.completed;
    } catch (_) {
      return false;
    }
  }

  Future<bool> _receiveReward() async {
    try {
      await ref.read(usageViewModelProvider.notifier).receiveAdReward();
      return true;
    } catch (_) {
      return false;
    }
  }
}

final adRewardViewModelProvider =
    NotifierProvider.autoDispose<AdRewardViewModel, AdRewardStatus>(
      AdRewardViewModel.new,
    );
