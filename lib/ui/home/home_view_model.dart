import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/clock.dart';
import '../../domain/models/store_notice.dart';
import '../store/view_models/notice_board_view_model.dart';
import '../store/views/notice_labels.dart';
import '../store/view_models/store_profile_view_model.dart';
import '../usage/view_models/usage_view_model.dart';

typedef HomeNotice = ({
  String text,
  String? period,
  bool pinned,
  NoticeStatus status,
  bool everyReply,
});

const _homeNoticeCount = 3;

/// 홈에 보여 줄 가게, 사용량, 공지 정보.
final homeSummaryProvider = Provider.autoDispose((ref) {
  final now = ref.watch(todayProvider);
  final next = DateTime(now.year, now.month + 1);
  return (
    storeName: ref.watch(savedStoreProfileProvider).value?.name ?? '',
    month: now.month,
    // 불러오는 중이거나 실패하면 null이다.
    remaining: ref.watch(usageViewModelProvider).value?.remainingCount,
    refillDate: '${next.month}월 1일',
    // 불러오는 중이거나 실패하면 null이다.
    notices: ref
        .watch(noticeBoardViewModelProvider)
        .value
        ?.recentForHome(_homeNoticeCount)
        .map<HomeNotice>(
          (notice) => (
            text: notice.content,
            period: noticePeriod(notice, now),
            pinned: notice.isPinned,
            status: notice.statusOn(now),
            everyReply: notice.insertion == NoticeInsertion.everyReply,
          ),
        )
        .toList(),
  );
});
