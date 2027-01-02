import 'package:flutter/foundation.dart';

/// 광고 한 번을 끝까지 보면 받는 답글 수.
const adRewardCount = 5;

/// 남은 답글이 이 수 이하이면 부족하다고 알린다.
const lowReplyCount = 3;

/// 이번 달 AI 답글 사용량. 매월 1일 0시에 새로 시작한다.
@immutable
class ReplyUsage {
  const ReplyUsage({
    required this.today,
    this.baseCount = 30,
    this.adCount = 0,
    this.usedCount = 0,
    this.dailyCounts = const {},
  });

  final DateTime today;
  final int baseCount;
  final int adCount;

  /// 만드는 중인 답글까지 센 횟수라 [dailyCounts]의 합과 다를 수 있다.
  final int usedCount;

  /// 날짜별로 쓴 횟수. 쓰지 않은 날은 없다.
  final Map<int, int> dailyCounts;

  int get remainingCount => baseCount + adCount - usedCount;

  ReplyUsage copyWith({DateTime? today, int? adCount}) => ReplyUsage(
    today: today ?? this.today,
    baseCount: baseCount,
    adCount: adCount ?? this.adCount,
    usedCount: usedCount,
    dailyCounts: dailyCounts,
  );
}
