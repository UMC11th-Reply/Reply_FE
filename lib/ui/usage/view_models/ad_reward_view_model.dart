import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart';

import '../../../data/repositories/usage_repository.dart';
import '../../../data/services/reward_ad_service.dart';
import '../../../domain/models/reply_usage.dart';
import '../../template/view_models/phrase_account_view_model.dart';
import 'usage_view_model.dart';

enum AdRewardStatus {
  idle,
  loading,

  /// 광고는 끝까지 봤지만 답글을 받지 못했다.
  rewardFailed,
}

class AdRewardViewModel extends Notifier<AdRewardStatus> {
  KeepAliveLink? _unpaid;

  /// 아직 보상을 받지 못한 광고를 보기 전의 사용량.
  ReplyUsage? _before;

  @override
  AdRewardStatus build() {
    // 계정이 바뀌면 앞 회원이 못 받은 보상을 잊는다.
    ref.watch(phraseAccountProvider.select((account) => account.value?.id));
    _unpaid = null;
    _before = null;
    return AdRewardStatus.idle;
  }

  /// 광고를 끝까지 보고 답글을 받았으면 true를 돌려준다.
  ///
  /// 보상을 비교할 사용량이나 광고를 불러오지 못하거나 중간에 닫으면 아무 안내 없이 처음 상태로 돌아간다.
  /// 이미 본 광고의 보상을 받지 못한 상태면 광고 없이 보상만 다시 받는다.
  Future<bool> watchAd() async {
    if (state == AdRewardStatus.loading) return false;
    state = AdRewardStatus.loading;
    // 못 받은 답글이 있으면 팝업을 닫았다 열어도 광고 없이 받을 수 있게 남겨 둔다.
    _unpaid ??= ref.keepAlive();
    final unpaid = _before;
    final before = unpaid ?? await _fetchUsage();
    final watched = before != null && (unpaid != null || await _showAd());
    var rewarded = false;
    var isUnpaid = false;
    if (watched) {
      try {
        await ref.read(usageViewModelProvider.notifier).receiveAdReward(before);
        rewarded = true;
      } on AdRewardNotReceived {
        // 다시 확인해도 없으면 새 광고를 볼 수 있게 한다. 늦게 들어온 보상은 사용량에 바로 보인다.
        isUnpaid = unpaid == null;
      } catch (_) {
        isUnpaid = true;
      }
    }
    if (!ref.mounted) return rewarded;
    _before = isUnpaid ? before : null;
    state = isUnpaid ? AdRewardStatus.rewardFailed : AdRewardStatus.idle;
    if (!isUnpaid) {
      _unpaid?.close();
      _unpaid = null;
    }
    return rewarded;
  }

  Future<ReplyUsage?> _fetchUsage() async {
    try {
      return await ref.read(usageViewModelProvider.notifier).fetchLatest();
    } catch (_) {
      return null;
    }
  }

  Future<bool> _showAd() async {
    try {
      final result = await ref.read(rewardAdServiceProvider).show();
      return result == RewardAdResult.completed;
    } catch (_) {
      return false;
    }
  }
}

final adRewardViewModelProvider =
    NotifierProvider.autoDispose<AdRewardViewModel, AdRewardStatus>(
      AdRewardViewModel.new,
    );
