import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/clock.dart';
import '../../domain/models/reply_record.dart';
import '../core/reply_buttons.dart';
import '../core/reply_icon.dart';
import '../core/reply_inputs.dart';
import '../core/reply_navigation.dart';
import '../core/reply_tokens.dart';
import '../store/views/notice_date_sheet.dart';
import '../store/views/notice_labels.dart';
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

  Future<void> pickPeriod(ReplyPeriod? current) async {
    final period = await showNoticeDateSheet(
      context,
      today: ref.read(todayProvider),
      edge: NoticeDateEdge.start,
      start: current?.start,
      end: current?.end,
      title: '날짜로 찾기',
      confirmLabel: '이 기간 답글 보기',
      past: true,
    );
    if (period != null && mounted) {
      ref.read(replyQueryProvider.notifier).showPeriod(period);
    }
  }

  Future<void> deleteAll(ReplyQuery query, int count) async {
    if (confirming) return;
    confirming = true;
    try {
      final (title, description) = _deletionText(
        query,
        count,
        ref.read(todayProvider),
      );
      final confirmed = await confirmDeletion(
        context,
        title: title,
        description: description,
      );
      if (!confirmed || !mounted) return;
      await ref
          .read(replyDeletionProvider.notifier)
          .deleteAll(period: query.period);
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
    final today = ref.watch(todayProvider);
    // 새로 받는 동안에는 앞서 받은 건수를 그대로 보여 준다.
    final counts = results.value?.causeCounts ?? const {};
    final causes = {
      if (query.filters.contains(ReplyFilter.complaint)) ...counts.keys,
      ?query.cause,
    };
    Widget pills(
      List<({String label, bool selected, VoidCallback onPressed})> items,
    ) => Wrap(
      spacing: 6,
      runSpacing: 8,
      children: [
        for (final (:label, :selected, :onPressed) in items)
          ReplyButton.pill(
            label: label,
            type: selected ? ReplyPillType.dark : ReplyPillType.light,
            onPressed: busy
                ? null
                : () {
                    focus.unfocus();
                    onPressed();
                  },
          ),
      ],
    );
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
                  ListenableBuilder(
                    listenable: focus,
                    builder: (context, field) => Row(
                      spacing: 8,
                      children: [
                        Expanded(child: field!),
                        // 검색하는 동안에는 이 자리에 [검색] 버튼이 나온다.
                        if (!focus.hasFocus)
                          _DateButton(
                            onPressed: busy
                                ? null
                                : () => pickPeriod(query.period),
                          ),
                      ],
                    ),
                    child: ReplyInputField.search(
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
                  ),
                  const SizedBox(height: 16),
                  pills([
                    for (final filter in <ReplyFilter?>[
                      null,
                      ...ReplyFilter.values,
                    ])
                      (
                        label: filter?.label ?? '전체',
                        selected: filter == null
                            ? query.filters.isEmpty
                            : query.filters.contains(filter),
                        onPressed: () => model.toggle(filter),
                      ),
                  ]),
                  if (causes.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    pills([
                      for (final cause in causes)
                        (
                          label: [cause.label, ?counts[cause]].join(' '),
                          selected: query.cause == cause,
                          onPressed: () => model.toggleCause(cause),
                        ),
                    ]),
                  ],
                  if (query.period case final period?) ...[
                    const SizedBox(height: 16),
                    _PeriodChip(
                      label: _periodText(
                        period,
                        (date) =>
                            '${date.year == today.year ? '' : '${date.year}.'}'
                            '${date.month}.${date.day}',
                      ),
                      onClear: busy ? null : () => model.showPeriod(null),
                    ),
                  ],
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
                    data: (page) => page.totalCount == 0
                        ? [HistoryEmpty(query: query)]
                        : [
                            Row(
                              children: [
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    '답글 ${page.totalCount}개',
                                    style: ReplyTextStyles.bodySMedium.copyWith(
                                      color: ReplyColors.gray600,
                                    ),
                                  ),
                                ),
                                ReplyButton.text(
                                  label: '전체 삭제',
                                  onPressed: busy
                                      ? null
                                      : () => deleteAll(query, page.totalCount),
                                ),
                              ],
                            ),
                            for (final MapEntry(:key, :value) in groupByDay(
                              page.items,
                            ).entries)
                              _DayGroup(day: key, today: today, records: value),
                            if (page.nextCursor case final cursor?)
                              _NextPage(
                                key: ValueKey(cursor),
                                load: ref
                                    .read(replyHistoryProvider.notifier)
                                    .loadMore,
                              ),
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

/// 전체 삭제 팝업의 제목과 설명 (1922:18815, 1922:18849).
(String, String) _deletionText(ReplyQuery query, int count, DateTime today) {
  // 검색이나 필터로 찾은 답글만 지우는 것으로 오해하지 않게 한다.
  final narrowed = query.keyword.isNotEmpty || query.filters.isNotEmpty;
  final period = query.period;
  if (period == null) {
    return (
      '답글 기록을 모두 삭제할까요?',
      '${narrowed ? '지금 보이는 답글뿐 아니라\n모든 답글이 삭제돼요.\n' : ''}'
          '삭제하면 되돌릴 수 없고\n월별 리포트 집계에서도 빠져요.',
    );
  }
  return (
    '${_periodText(period, (date) => noticeShortDate(date, today))}\n'
        '답글만 삭제할까요?',
    '${narrowed ? '지금 보이는 답글뿐 아니라\n고른 기간의 답글이 모두 삭제돼요.' : '고른 기간의 답글 $count개만 삭제돼요.'}\n'
        '삭제하면 되돌릴 수 없어요.',
  );
}

/// 예) 11.10~11.20. 하루만 골랐으면 날짜를 하나만 쓴다.
String _periodText(ReplyPeriod period, String Function(DateTime) label) => [
  label(period.start),
  if (period.start != period.end) label(period.end),
].join('~');

class _DateButton extends StatelessWidget {
  const _DateButton({required this.onPressed});
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
    onPressed: onPressed,
    tooltip: '날짜로 찾기',
    style: ButtonStyle(
      fixedSize: const WidgetStatePropertyAll(Size.square(44)),
      padding: const WidgetStatePropertyAll(EdgeInsets.zero),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      side: const WidgetStatePropertyAll(
        BorderSide(color: ReplyColors.gray200),
      ),
      shape: const WidgetStatePropertyAll(
        RoundedRectangleBorder(borderRadius: ReplyRadius.r12),
      ),
      overlayColor: const WidgetStatePropertyAll(Colors.transparent),
      backgroundColor: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.pressed)
            ? ReplyColors.gray100
            : ReplyColors.white,
      ),
    ),
    icon: Image.asset(
      'assets/ui/calendar_search.png',
      width: 22,
      height: 22,
      excludeFromSemantics: true,
    ),
  );
}

/// 고른 기간. ✕를 누르면 푼다 (1922:18508).
class _PeriodChip extends StatelessWidget {
  const _PeriodChip({required this.label, required this.onClear});
  final String label;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) => Align(
    alignment: Alignment.centerLeft,
    child: Material(
      color: ReplyColors.white,
      borderRadius: ReplyRadius.r20,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 9, 0, 9),
              child: Text(
                label,
                style: ReplyTextStyles.bodySMedium.copyWith(
                  color: ReplyColors.black,
                ),
              ),
            ),
          ),
          Semantics(
            label: '기간 지우기',
            button: true,
            child: InkWell(
              borderRadius: ReplyRadius.r20,
              onTap: onClear,
              child: const Padding(
                padding: EdgeInsets.fromLTRB(6, 12, 10, 12),
                child: ReplyIcon(
                  ReplyGlyph.close,
                  size: 14,
                  color: ReplyColors.gray600,
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// 목록 끝에 닿으면 다음 답글을 받는다.
class _NextPage extends StatefulWidget {
  const _NextPage({super.key, required this.load});
  final Future<void> Function() load;

  @override
  State<_NextPage> createState() => _NextPageState();
}

class _NextPageState extends State<_NextPage> {
  bool failed = false;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      await widget.load();
    } catch (_) {
      if (mounted) setState(() => failed = true);
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 16),
    child: failed
        ? ReplyLoadError(
            onRetry: () {
              setState(() => failed = false);
              load();
            },
          )
        : const Center(child: CircularProgressIndicator()),
  );
}

class _DayGroup extends StatelessWidget {
  const _DayGroup({
    required this.day,
    required this.today,
    required this.records,
  });
  final DateTime day;
  final DateTime today;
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
            day == today ? '오늘' : dayLabel(day),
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
