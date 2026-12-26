import 'package:flutter_riverpod/flutter_riverpod.dart';

enum RewardAdResult { completed, dismissed, failed }

abstract interface class RewardAdService {
  /// 광고를 띄우고, 광고가 닫힌 뒤 결과를 돌려준다.
  Future<RewardAdResult> show();
}

/// 광고 SDK를 붙이기 전까지 쓰는 가짜 광고. 화면 없이 잠시 뒤 결과만 돌려준다.
///
/// 중간에 닫은 상황은 `--dart-define=FAKE_AD=dismissed`,
/// 불러오지 못한 상황은 `--dart-define=FAKE_AD=failed`로 실행해 확인한다.
class FakeRewardAdService implements RewardAdService {
  const FakeRewardAdService();

  static const _result = String.fromEnvironment('FAKE_AD');
  static const _delay = Duration(seconds: 1);

  @override
  Future<RewardAdResult> show() async {
    await Future<void>.delayed(_delay);
    return RewardAdResult.values.asNameMap()[_result] ??
        RewardAdResult.completed;
  }
}

final rewardAdServiceProvider = Provider<RewardAdService>(
  (ref) => const FakeRewardAdService(),
);
