import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/clock.dart';
import '../../../data/repositories/usage_repository.dart';
import '../../../domain/models/reply_usage.dart';
import '../../core/app_resume.dart';

/// 홈 카드, 상세 화면, 광고 팝업이 함께 보는 이번 달 사용량.
class UsageViewModel extends AsyncNotifier<ReplyUsage> {
  @override
  Future<ReplyUsage> build() {
    // 날짜가 바뀌면 다시 불러온다. 매월 1일에 새로 시작하기 때문이다.
    ref.watch(todayProvider);
    // 키보드에서 쓴 횟수가 보이도록 앱으로 돌아올 때마다 다시 불러온다.
    ref.watch(appResumeProvider);
    return ref.watch(usageRepositoryProvider).fetch();
  }

  /// 광고를 보기 직전의 사용량. 보상이 들어왔는지 비교할 때 쓴다.
  Future<ReplyUsage> fetchLatest() => ref.read(usageRepositoryProvider).fetch();

  Future<void> receiveAdReward(ReplyUsage before) async {
    final usage = await ref
        .read(usageRepositoryProvider)
        .receiveAdReward(before);
    if (!ref.mounted) return;
    // 광고가 닫힐 때 보낸 조회가 늦게 와서 보상 전 값으로 덮지 않게 새로 불러온다.
    ref.invalidateSelf();
    try {
      await future;
    } catch (_) {
      if (ref.mounted) state = AsyncData(usage);
    }
  }
}

final usageViewModelProvider =
    AsyncNotifierProvider.autoDispose<UsageViewModel, ReplyUsage>(
      UsageViewModel.new,
      retry: (_, _) => null,
    );
