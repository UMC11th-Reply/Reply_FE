import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/clock.dart';
import '../store/view_models/store_profile_view_model.dart';
import '../usage/view_models/usage_view_model.dart';

typedef HomeNotice = ({String text, String? period, bool pinned});

// 각 기능에서 표시 데이터를 제공하기 전까지 사용하는 합성 예시.
final homeSummaryProvider = Provider((ref) {
  final now = ref.watch(todayProvider);
  final next = DateTime(now.year, now.month + 1);
  return (
    storeName: ref.watch(storeNameProvider).value ?? '',
    month: now.month,
    // 불러오는 중이거나 실패하면 null이다.
    remaining: ref.watch(usageViewModelProvider).value?.remainingCount,
    refillDate: '${next.month}월 1일',
    notices: <HomeNotice>[
      (text: '단체 주문은 하루 전에 전화로 말씀해 주세요.', period: null, pinned: true),
      (
        text: '이달 한 달간 음료 주문 시 쿠키를 드려요.',
        period: '${now.month}월 ${DateTime(now.year, now.month + 1, 0).day}일까지',
        pinned: false,
      ),
      (
        text: '다음 달 첫날은 매장 정비로 하루 쉬어요.',
        period: '${next.month}월 1일까지',
        pinned: false,
      ),
    ],
  );
});
