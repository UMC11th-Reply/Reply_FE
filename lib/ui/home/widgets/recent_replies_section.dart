import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/reply_buttons.dart';
import '../../core/reply_navigation.dart';
import '../../history/reply_history_view_model.dart';
import '../../history/widgets/reply_history_widgets.dart';

class RecentRepliesSection extends ConsumerWidget {
  const RecentRepliesSection({super.key, required this.onGuide});
  final VoidCallback onGuide;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final recent = ref.watch(recentRepliesProvider);
    final populated = recent.value?.isNotEmpty ?? false;
    final now = DateTime.now();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!populated) const SizedBox(height: 7),
        ReplySectionTitle(
          title: '최근 만든 답글',
          action: populated
              ? ReplyButton.link(
                  label: '전체보기',
                  onPressed: () {
                    if (ModalRoute.isCurrentOf(context) == true) {
                      context.push('/replies');
                    }
                  },
                )
              : null,
        ),
        recent.when(
          // 앱으로 돌아와 다시 받는 동안에는 보던 답글을 그대로 둔다.
          skipLoadingOnReload: true,
          skipLoadingOnRefresh: false,
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) => ReplyLoadError(
            onRetry: () => ref.invalidate(recentRepliesProvider),
          ),
          data: (records) => records.isEmpty
              ? Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: HistoryEmpty(onGuide: onGuide),
                )
              : Column(
                  spacing: 4,
                  children: [
                    for (final (index, record) in records.indexed)
                      RecordRow(
                        record,
                        time: recentTime(record.createdAt.toLocal(), now),
                        divider: index < records.length - 1,
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}
