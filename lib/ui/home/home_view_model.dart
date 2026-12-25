import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/clock.dart';
import '../store/view_models/notice_board_view_model.dart';
import '../store/views/notice_labels.dart';

typedef HomeNotice = ({String text, String? period, bool pinned});

// 각 기능에서 표시 데이터를 제공하기 전까지 사용하는 합성 예시.
final homeSummaryProvider = Provider((ref) {
  final clock = ref.watch(clockProvider);
  final now = clock();
  // 앱을 켜 둔 채 날짜가 바뀌면 다시 열 때 오늘 기준으로 계산한다.
  final lifecycle = AppLifecycleListener(
    onResume: () {
      if (!DateUtils.isSameDay(clock(), now)) ref.invalidateSelf();
    },
  );
  ref.onDispose(lifecycle.dispose);
  final next = DateTime(now.year, now.month + 1);
  final last = DateTime(now.year, now.month, 0);
  return (
    storeName: '모모 카페',
    month: now.month,
    remaining: 21,
    refillDate: '${next.month}월 1일',
    reportMonth: last.month,
    // 불러오는 중이거나 실패하면 null이다.
    notices: ref
        .watch(noticeBoardViewModelProvider)
        .value
        ?.notices
        .where((notice) => !notice.isExpired(now))
        .map<HomeNotice>(
          (notice) => (
            text: notice.content,
            period: noticePeriod(notice, now),
            pinned: notice.isPinned,
          ),
        )
        .toList(),
  );
});
