import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/repositories/report_repository.dart';
import '../../../domain/models/monthly_report.dart';
import '../../core/reply_navigation.dart';
import '../../core/reply_rows.dart';
import '../../core/reply_tokens.dart';
import '../../history/widgets/reply_history_widgets.dart';
import '../view_models/report_view_model.dart';
import '../widgets/report_sections.dart';

/// 홈(E101)과 마이(G106)가 함께 쓰는 월별 리포트 상세.
class MonthlyReportScreen extends ConsumerStatefulWidget {
  const MonthlyReportScreen({
    super.key,
    required this.onBack,
    this.initialMonth,
    this.showImprovement = false,
    this.onOpenReviews,
    this.onAddNotice,
  });

  final VoidCallback onBack;

  /// null이면 가장 최근에 발행된 월을 연다.
  final YearMonth? initialMonth;

  /// '고쳐볼 점'은 홈 시안(13:13252)에만 있다.
  final bool showImprovement;
  final void Function(YearMonth month, String issue)? onOpenReviews;
  final ValueChanged<String>? onAddNotice;

  @override
  ConsumerState<MonthlyReportScreen> createState() => _ReportState();
}

class _ReportState extends ConsumerState<MonthlyReportScreen> {
  late YearMonth? _selected = widget.initialMonth;

  void _pending() => showReplyToast(context, '준비 중인 기능이에요.');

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
                skipLoadingOnRefresh: false,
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
                data: (reports) =>
                    _content([for (final report in reports) report.month]),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// [months]는 최신순이다.
  Widget _content(List<YearMonth> months) {
    if (months.isEmpty) {
      return _Page(
        children: [_inset(const ReportMessage(message: '아직 도착한 리포트가 없어요.'))],
      );
    }
    final month = _selected ?? months.first;
    final index = months.indexOf(month);
    if (index == -1) return _Page(children: [_unavailable()]);

    void select(int target) => setState(() => _selected = months[target]);
    final report = ref.watch(monthlyReportProvider(month));
    return _Page(
      // 월을 바꾸면 새 리포트의 처음부터 보여 준다.
      key: ValueKey(month),
      children: [
        _inset(
          ReportMonthSwitcher(
            month: month,
            onOlder: index < months.length - 1 ? () => select(index + 1) : null,
            onNewer: index > 0 ? () => select(index - 1) : null,
          ),
        ),
        const SizedBox(height: 14),
        ...report.when(
          skipLoadingOnRefresh: false,
          loading: () => [const _Loading()],
          error: (error, _) => [
            if (error is ReportNotFound)
              _unavailable()
            else
              _inset(
                ReportMessage(
                  message: '리포트를 불러오지 못했어요.',
                  actionLabel: '다시 시도',
                  onAction: () => ref.invalidate(monthlyReportProvider(month)),
                ),
              ),
          ],
          data: _sections,
        ),
      ],
    );
  }

  Widget _unavailable() => _inset(
    ReportMessage(
      message: '볼 수 있는 기간이 지났거나\n아직 도착하지 않은 리포트예요.',
      actionLabel: '최신 리포트 보기',
      onAction: () {
        setState(() => _selected = null);
        ref.invalidate(publishedReportsProvider);
      },
    ),
  );

  List<Widget> _sections(MonthlyReport report) {
    const gap = SizedBox(height: ReplySpacing.s16);
    final improvement = widget.showImprovement ? report.improvement : null;
    final hasDetails =
        report.topIssues.isNotEmpty ||
        improvement != null ||
        report.menuReactions.isNotEmpty ||
        report.praiseQuotes.isNotEmpty ||
        report.requests.isNotEmpty;
    return [
      _inset(ReportSummaryCard(report: report)),
      if (report.counts.total > 0) ...[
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
                    onReviews: () => switch (widget.onOpenReviews) {
                      final open? => open(report.month, issue.label),
                      null => _pending(),
                    },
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
              onAddNotice: () => switch (widget.onAddNotice) {
                final add? => add(improvement.suggestedNotice),
                null => _pending(),
              },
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
      ],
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
