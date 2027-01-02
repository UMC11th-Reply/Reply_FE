import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/repositories/report_repository.dart';
import '../../../domain/models/monthly_report.dart';
import '../../../domain/models/reply_record.dart';
import '../../core/reply_navigation.dart';
import '../../core/reply_rows.dart';
import '../../core/reply_tokens.dart';
import '../../history/reply_history_view_model.dart';
import '../../store/views/notice_empty_card.dart';
import '../view_models/report_view_model.dart';
import '../widgets/report_sections.dart';

/// 홈(E101)과 마이(G106)가 함께 쓰는 월별 리포트 상세.
class MonthlyReportScreen extends ConsumerStatefulWidget {
  const MonthlyReportScreen({
    super.key,
    required this.onBack,
    required this.onOpenHistory,
    required this.onKeyboardGuide,
    this.initialMonth,
    this.onAddNotice,
  });

  final VoidCallback onBack;

  /// 답글 히스토리를 열고, 닫힐 때 끝난다.
  final Future<void> Function() onOpenHistory;
  final VoidCallback onKeyboardGuide;

  /// null이거나 볼 수 없는 월이면 가장 최근 리포트를 연다.
  final YearMonth? initialMonth;

  /// '고쳐볼 점'은 홈 시안(13:13252)에만 있다. null이면 보여 주지 않는다.
  final ValueChanged<String>? onAddNotice;

  @override
  ConsumerState<MonthlyReportScreen> createState() => _ReportState();
}

class _ReportState extends ConsumerState<MonthlyReportScreen> {
  late YearMonth? _selected = widget.initialMonth;

  /// 그 달에 이 원인으로 나눈 불만 답글을 히스토리에서 보여 준다.
  Future<void> _openReviews(YearMonth month, ReviewCause cause) async {
    // 히스토리를 닫을 때까지 고른 조건을 붙잡아 둔다.
    final query = ref.listenManual(replyQueryProvider, (_, _) {});
    ref.read(replyQueryProvider.notifier).showComplaints(cause, (
      start: DateTime(month.year, month.month),
      end: DateTime(month.year, month.month + 1, 0),
    ));
    await widget.onOpenHistory();
    query.close();
  }

  @override
  Widget build(BuildContext context) {
    final published = ref.watch(publishedReportsProvider);
    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            ReplyTopBar(title: '월별 리포트', onBack: widget.onBack),
            Expanded(
              child: published.when(
                // 앱으로 돌아와 다시 받는 동안이나 받지 못했을 때는 보던 리포트를 그대로 둔다.
                skipLoadingOnReload: true,
                skipLoadingOnRefresh: false,
                skipError: true,
                loading: () => const _Loading(),
                error: (_, _) => _Page(
                  children: [
                    _inset(
                      ReportMessage(
                        message: '리포트를 불러오지 못했어요.',
                        actionLabel: '다시 시도',
                        onAction: () =>
                            ref.invalidate(publishedReportsProvider),
                      ),
                    ),
                  ],
                ),
                data: _content,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// [reports]는 최신순이다. 가장 오래된 리포트의 달부터 지난달까지 볼 수 있다.
  Widget _content(List<PublishedReport> reports) {
    final latest = reports.firstOrNull?.month;
    var last = ref.watch(reportMonthProvider).previous;
    // 기기 시계가 늦어도 도착한 리포트는 볼 수 있게 한다.
    if (latest != null && latest.compareTo(last) > 0) last = latest;
    final first = reports.lastOrNull?.month ?? last;
    final month = switch (_selected) {
      final month?
          when month.compareTo(first) >= 0 && month.compareTo(last) <= 0 =>
        month,
      _ => latest ?? last,
    };

    void select(YearMonth month) => setState(() => _selected = month);
    ref.listen(monthlyReportProvider(month), (_, report) {
      // 읽음 표시에 실패해도 리포트를 보는 데 지장이 없어 알리지 않는다.
      if (report is AsyncData && !report.isLoading) {
        ref.read(reportArrivalProvider).markRead(month).ignore();
      }
    });
    return _Page(
      // 월을 바꾸면 새 리포트의 처음부터 보여 준다.
      key: ValueKey(month),
      children: [
        _inset(
          ReportMonthSwitcher(
            month: month,
            onOlder: month == first ? null : () => select(month.previous),
            onNewer: month == last ? null : () => select(month.next),
          ),
        ),
        const SizedBox(height: 14),
        ...ref
            .watch(monthlyReportProvider(month))
            .when(
              skipLoadingOnRefresh: false,
              loading: () => [const _Loading()],
              error: (error, _) => [
                error is ReportNotFound
                    ? _empty(month)
                    : _inset(
                        ReportMessage(
                          message: '리포트를 불러오지 못했어요.',
                          actionLabel: '다시 시도',
                          onAction: () =>
                              ref.invalidate(monthlyReportProvider(month)),
                        ),
                      ),
              ],
              data: (report) => report.counts.total == 0
                  ? [_empty(month)]
                  : _sections(report),
            ),
      ],
    );
  }

  /// 답글이 없던 달과 답글을 모두 지운 달 (1642:17910).
  Widget _empty(YearMonth month) => _inset(
    NoticeEmptyCard(
      title: '${month.month}월 리포트가 없어요',
      description:
          '${month.month}월에는 리포트로 보여 줄 답글이 없어요\n'
          '키보드로 답글을 달면 다음 달 1일에 리포트를 보내 드려요',
      actionLabel: '키보드 설정 가이드 보기',
      showArrow: true,
      onAction: widget.onKeyboardGuide,
    ),
  );

  List<Widget> _sections(MonthlyReport report) {
    const gap = SizedBox(height: ReplySpacing.s16);
    final onAddNotice = widget.onAddNotice;
    final improvement = onAddNotice == null ? null : report.improvement;
    final hasDetails =
        report.topIssues.isNotEmpty ||
        improvement != null ||
        report.menuReactions.isNotEmpty ||
        report.praiseQuotes.isNotEmpty ||
        report.requests.isNotEmpty;
    return [
      _inset(ReportSummaryCard(report: report)),
      gap,
      _inset(ReportSituationCard(situations: report.situations)),
      if (hasDetails) ...[
        gap,
        const ColoredBox(
          color: ReplyColors.gray100,
          child: SizedBox(height: 13),
        ),
      ],
      if (report.topIssues.isNotEmpty) ...[
        gap,
        _inset(
          const ReportSectionHeader(
            title: '아쉬운 점 TOP 3',
            subtitle: '불만 리뷰에서 많이 나온 이유예요',
          ),
        ),
        gap,
        _inset(
          ReportRowsCard(
            vertical: ReplySpacing.s6,
            rows: [
              for (final (index, issue) in report.topIssues.indexed)
                ReportIssueRow(
                  rank: index + 1,
                  issue: issue,
                  onReviews: () => _openReviews(report.month, issue.cause),
                ),
            ],
          ),
        ),
      ],
      if (improvement != null) ...[
        gap,
        _inset(
          ReportImprovementCard(
            improvement: improvement,
            onAddNotice: () => onAddNotice!(improvement.suggestedNotice),
          ),
        ),
      ],
      if (report.menuReactions.isNotEmpty ||
          report.praiseQuotes.isNotEmpty) ...[
        gap,
        _inset(
          ReportSectionHeader(
            title: '받은 칭찬',
            subtitle: report.menuReactions.isEmpty
                ? null
                : '리뷰에 메뉴 이름이 나온 것만 셌어요',
          ),
        ),
      ],
      if (report.menuReactions.isNotEmpty) ...[
        gap,
        _inset(
          ReportRowsCard(
            rows: [
              for (final reaction in report.menuReactions)
                ReplyMenuReactionRow(
                  menu: reaction.menu,
                  good: '${reaction.good}',
                  bad: '${reaction.bad}',
                ),
            ],
          ),
        ),
      ],
      for (final (index, quote) in report.praiseQuotes.indexed) ...[
        index == 0 ? gap : const SizedBox(height: ReplySpacing.s8),
        _inset(ReportQuote(quote: quote)),
      ],
      if (report.requests.isNotEmpty) ...[
        gap,
        _inset(const ReportSectionHeader(title: '자주 나온 요청')),
        gap,
        _inset(
          ReportRowsCard(
            divided: false,
            rows: [
              for (final request in report.requests)
                ReplyCountRow(
                  label: request.label,
                  count: '${request.count}건',
                  showDot: false,
                ),
            ],
          ),
        ),
      ],
      const SizedBox(height: ReplySpacing.s24),
      _inset(
        Text(
          'AI가 리뷰를 나누고 요약한 결과라 실제와 다를 수 있어요.',
          textAlign: TextAlign.center,
          style: ReplyTextStyles.caption.copyWith(color: ReplyColors.gray400),
        ),
      ),
    ];
  }
}

Widget _inset(Widget child) => Padding(
  padding: const EdgeInsets.symmetric(horizontal: ReplySpacing.s20),
  child: child,
);

class _Page extends StatelessWidget {
  const _Page({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: EdgeInsets.only(
      top: ReplySpacing.s6,
      bottom: 48 + MediaQuery.paddingOf(context).bottom,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: children,
    ),
  );
}

class _Loading extends StatelessWidget {
  const _Loading();

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.symmetric(vertical: 64),
    child: Center(child: CircularProgressIndicator()),
  );
}
