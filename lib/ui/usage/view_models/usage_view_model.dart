import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/clock.dart';
import '../../../data/repositories/usage_repository.dart';
import '../../../domain/models/reply_usage.dart';

/// 홈 카드, 상세 화면, 광고 팝업이 함께 보는 이번 달 사용량.
class UsageViewModel extends AsyncNotifier<ReplyUsage> {
  @override
  Future<ReplyUsage> build() {
    // 날짜가 바뀌면 다시 불러온다. 매월 1일에 새로 시작하기 때문이다.
    ref.watch(todayProvider);
    return ref.watch(usageRepositoryProvider).fetch();
  }

  Future<void> receiveAdReward() async {
    final usage = await ref.read(usageRepositoryProvider).receiveAdReward();
    if (ref.mounted) state = AsyncData(usage);
  }
}

final usageViewModelProvider =
    AsyncNotifierProvider<UsageViewModel, ReplyUsage>(
      UsageViewModel.new,
      retry: (_, _) => null,
    );
