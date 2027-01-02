import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

import '../repositories/member_repository.dart';

enum RewardAdResult { completed, dismissed, failed }

abstract interface class RewardAdService {
  /// 광고를 띄우고, 광고가 닫힌 뒤 결과를 돌려준다.
  Future<RewardAdResult> show();
}

/// 구글이 공개한 iOS 보상형 테스트 광고. 실제 광고는 실행할 때 번호를 넣는다.
const _adUnitId = String.fromEnvironment(
  'ADMOB_REWARD_AD_UNIT_ID',
  defaultValue: 'ca-app-pub-3940256099942544/1712485313',
);

/// 불러온 광고와 보상을 받을 회원의 번호.
typedef _LoadedAd = (RewardedAd, String);

class AdMobRewardAdService implements RewardAdService {
  const AdMobRewardAdService(this._fetchMemberId);

  /// 서버는 광고에 담긴 회원 번호로 보상을 준다.
  final Future<String> Function() _fetchMemberId;

  // 광고가 오지 않아도 팝업이 계속 잠겨 있지 않게 한다.
  static const _loadTimeout = Duration(seconds: 15);

  @override
  Future<RewardAdResult> show() async {
    final loaded = await _load();
    if (loaded == null) return RewardAdResult.failed;
    final (ad, memberId) = loaded;

    final closed = Completer<RewardAdResult>();
    var earned = false;
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (_) => closed.complete(
        earned ? RewardAdResult.completed : RewardAdResult.dismissed,
      ),
      onAdFailedToShowFullScreenContent: (_, _) =>
          closed.complete(RewardAdResult.failed),
    );
    try {
      await ad.setServerSideOptions(
        ServerSideVerificationOptions(userId: memberId),
      );
      await ad.show(onUserEarnedReward: (_, _) => earned = true);
      return await closed.future;
    } finally {
      unawaited(ad.dispose());
    }
  }

  Future<_LoadedAd?> _load() async {
    final loaded = Completer<_LoadedAd?>();
    final timer = Timer(_loadTimeout, () {
      if (!loaded.isCompleted) loaded.complete(null);
    });
    unawaited(_request(loaded));
    final result = await loaded.future;
    timer.cancel();
    return result;
  }

  Future<void> _request(Completer<_LoadedAd?> loaded) async {
    try {
      final memberId = await _fetchMemberId();
      await MobileAds.instance.initialize();
      if (loaded.isCompleted) return;
      await RewardedAd.load(
        adUnitId: _adUnitId,
        request: const AdRequest(),
        rewardedAdLoadCallback: RewardedAdLoadCallback(
          onAdLoaded: (ad) => loaded.isCompleted
              ? ad.dispose()
              : loaded.complete((ad, memberId)),
          onAdFailedToLoad: (_) {
            if (!loaded.isCompleted) loaded.complete(null);
          },
        ),
      );
    } catch (_) {
      if (!loaded.isCompleted) loaded.complete(null);
    }
  }
}

/// 광고 결과를 정해 두고 화면을 확인할 때 쓰는 가짜 광고.
///
/// `--dart-define=FAKE_AD=completed`처럼 [RewardAdResult]의 이름을 넣어 실행한다.
class FakeRewardAdService implements RewardAdService {
  const FakeRewardAdService(this._result);

  final RewardAdResult _result;
  static const _delay = Duration(seconds: 1);

  @override
  Future<RewardAdResult> show() => Future.delayed(_delay, () => _result);
}

const _fakeAd = String.fromEnvironment('FAKE_AD');

final rewardAdServiceProvider = Provider<RewardAdService>((ref) {
  final fakeResult = RewardAdResult.values.asNameMap()[_fakeAd];
  return fakeResult == null
      ? AdMobRewardAdService(ref.watch(memberRepositoryProvider).fetchMyId)
      : FakeRewardAdService(fakeResult);
});
