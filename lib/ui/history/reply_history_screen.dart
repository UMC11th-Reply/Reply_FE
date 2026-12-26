import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/models/reply_record.dart';
import '../core/reply_buttons.dart';
import '../core/reply_inputs.dart';
import '../core/reply_navigation.dart';
import '../core/reply_tokens.dart';
import 'reply_history_view_model.dart';
import 'widgets/reply_history_widgets.dart';

class ReplyHistoryScreen extends ConsumerStatefulWidget {
  const ReplyHistoryScreen({super.key});

  @override
  ConsumerState<ReplyHistoryScreen> createState() => _HistoryState();
}

class _HistoryState extends ConsumerState<ReplyHistoryScreen> {
  final search = TextEditingController();
  final focus = FocusNode();
  bool confirming = false;

  @override
  void dispose() {
    search.dispose();
    focus.dispose();
    super.dispose();
  }

  Future<void> deleteAll(int count) async {
    if (confirming ||
        focus.hasFocus ||
        search.text.isNotEmpty ||
        !ref.read(replyQueryProvider).isUnrestricted) {
      return;
    }
    confirming = true;
    try {
      if (!await confirmDeletion(context, count: count) || !mounted) return;
      final current = ref.read(replyHistoryProvider);
      if (current.isLoading ||
          current.hasError ||
          current.value?.count != count) {
        return;
      }
      await ref
          .read(replyDeletionProvider.notifier)
          .deleteAll(draft: search.text);
    } catch (_) {
      if (mounted) showReplyToast(context, '삭제하지 못했어요. 다시 시도해 주세요.');
    } finally {
      confirming = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final query = ref.watch(replyQueryProvider);
    final results = ref.watch(replyHistoryProvider);
    final busy = ref.watch(replyDeletionProvider);
    final model = ref.read(replyQueryProvider.notifier);
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            ReplyTopBar(
              title: '답글 히스토리',
              onBack: () => Navigator.maybePop(context),
            ),
            Expanded(
              child: ListView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
                children: [
                  ReplyInputField.search(
                    controller: search,
                    focusNode: focus,
                    placeholder: '리뷰나 답글 내용으로 찾기',
                    onChanged: (value) {
                      if (value.isEmpty) model.search('');
                    },
                    onSearch: (word) {
                      focus.unfocus();
                      model.search(word);
                    },
                  ),
                  const SizedBox(height: 16),
                  Wrap(
                    spacing: 6,
                    runSpacing: 8,
                    children: [
                      for (final filter in <ReplyFilter?>[
                        null,
                        ...ReplyFilter.values,
                      ])
                        ReplyButton.pill(
                          label: filter?.label ?? '전체',
                          type:
                              (filter == null
                                  ? query.filters.isEmpty
                                  : query.filters.contains(filter))
                              ? ReplyPillType.dark
                              : ReplyPillType.light,
                          onPressed: busy
                              ? null
                              : () {
                                  focus.unfocus();
                                  model.toggle(filter);
                                },
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  ...results.when<List<Widget>>(
                    skipLoadingOnRefresh: false,
                    loading: () => [
                      const Center(child: CircularProgressIndicator()),
                    ],
                    error: (_, _) => [
                      ReplyLoadError(
                        onRetry: () => ref.invalidate(replyHistoryProvider),
                      ),
                    ],
                    data: (data) => data.count == 0
                        ? [HistoryEmpty(query: query)]
                        : [
                            Row(
                              children: [
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    '답글 ${data.count}개',
                                    style: ReplyTextStyles.bodySMedium.copyWith(
                                      color: ReplyColors.gray600,
                                    ),
                                  ),
                                ),
                                ListenableBuilder(
                                  listenable: Listenable.merge([search, focus]),
                                  builder: (context, _) {
                                    final enabled =
                                        query.isUnrestricted &&
                                        search.text.isEmpty &&
                                        !focus.hasFocus &&
                                        !busy;
                                    return ReplyButton.text(
                                      label: '전체 삭제',
                                      onPressed: enabled
                                          ? () => deleteAll(data.count)
                                          : null,
                                    );
                                  },
                                ),
                              ],
                            ),
                            for (final group in data.groups.entries)
                              _DayGroup(day: group.key, records: group.value),
                          ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DayGroup extends StatelessWidget {
  const _DayGroup({required this.day, required this.records});
  final DateTime day;
  final List<ReplyRecord> records;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(
            DateUtils.isSameDay(day, DateTime.now()) ? '오늘' : dayLabel(day),
            style: ReplyTextStyles.caption.copyWith(color: ReplyColors.gray400),
          ),
        ),
        Container(
          decoration: const BoxDecoration(
            color: ReplyColors.white,
            borderRadius: ReplyRadius.r18,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            children: [
              for (final (index, record) in records.indexed)
                RecordRow(
                  record,
                  time: timeLabel(record.createdAt.toLocal()),
                  divider: index < records.length - 1,
                ),
            ],
          ),
        ),
      ],
    ),
  );
}
