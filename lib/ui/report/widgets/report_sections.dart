import 'package:flutter/material.dart';

import '../../../domain/models/monthly_report.dart';
import '../../core/reply_buttons.dart';
import '../../core/reply_icon.dart';
import '../../core/reply_rows.dart';
import '../../core/reply_tokens.dart';

class ReportMonthSwitcher extends StatelessWidget {
  const ReportMonthSwitcher({
    super.key,
    required this.month,
    required this.onOlder,
    required this.onNewer,
  });
  final YearMonth month;
  final VoidCallback? onOlder;
  final VoidCallback? onNewer;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    spacing: ReplySpacing.s6,
    children: [
      _MonthButton(label: '이전 달', onPressed: onOlder),
      Flexible(
        child: Semantics(
          liveRegion: true,
          child: Text(
            month.label,
            textAlign: TextAlign.center,
            style: ReplyTextStyles.bodyMLBold.copyWith(
              color: ReplyColors.black,
            ),
          ),
        ),
      ),
      _MonthButton(label: '다음 달', onPressed: onNewer, newer: true),
    ],
  );
}

class _MonthButton extends StatelessWidget {
  const _MonthButton({
    required this.label,
    required this.onPressed,
    this.newer = false,
  });
  final String label;
  final VoidCallback? onPressed;
  final bool newer;

  // 보이는 원은 32, 터치 영역은 44다.
  @override
  Widget build(BuildContext context) => IconButton(
    onPressed: onPressed,
    tooltip: label,
    padding: EdgeInsets.zero,
    constraints: const BoxConstraints.tightFor(width: 44, height: 44),
    style: IconButton.styleFrom(
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    ),
    icon: Container(
      width: 32,
      height: 32,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        color: ReplyColors.white,
        shape: BoxShape.circle,
      ),
      child: RotatedBox(
        quarterTurns: newer ? 2 : 0,
        child: ReplyIcon(
          ReplyGlyph.back,
          size: 20,
          color: onPressed == null ? ReplyColors.gray200 : null,
        ),
      ),
    ),
  );
}

class ReportCard extends StatelessWidget {
  const ReportCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(ReplySpacing.s20),
  });
  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Container(
    decoration: const BoxDecoration(
      color: ReplyColors.white,
      borderRadius: ReplyRadius.r18,
    ),
    padding: padding,
    child: child,
  );
}

/// 여러 행을 구분선으로 나눠 담는 카드.
class ReportRowsCard extends StatelessWidget {
  const ReportRowsCard({
    super.key,
    required this.rows,
    this.vertical = ReplySpacing.s8,
    this.divided = true,
  });
  final List<Widget> rows;
  final double vertical;
  final bool divided;

  @override
  Widget build(BuildContext context) => ReportCard(
    padding: EdgeInsets.symmetric(
      horizontal: ReplySpacing.s20,
      vertical: vertical,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (index, row) in rows.indexed) ...[
          if (divided && index > 0)
            const Divider(height: 1, thickness: 1, color: ReplyColors.gray100),
          row,
        ],
      ],
    ),
  );
}

class ReportSectionHeader extends StatelessWidget {
  const ReportSectionHeader({super.key, required this.title, this.subtitle});
  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(
      ReplySpacing.s4,
      ReplySpacing.s8,
      ReplySpacing.s4,
      0,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: ReplySpacing.s4,
      children: [
        Semantics(
          header: true,
          child: Text(
            title,
            style: ReplyTextStyles.bodyLBold.copyWith(color: ReplyColors.black),
          ),
        ),
        if (subtitle case final text?)
          Text(
            text,
            style: ReplyTextStyles.bodyS.copyWith(color: ReplyColors.gray600),
          ),
      ],
    ),
  );
}

class ReportSummaryCard extends StatelessWidget {
  const ReportSummaryCard({super.key, required this.report});
  final MonthlyReport report;

  @override
  Widget build(BuildContext context) {
    final counts = report.counts;
    final previous = report.previousCounts;
    final stats = [
      _Stat('답글 단 리뷰', counts.total, previous?.total),
      _Stat('칭찬', counts.praise, previous?.praise),
      _Stat('확인 필요', counts.needsCheck, previous?.needsCheck),
    ];
    final headline = counts.total == 0 ? '이 달에는 답글 단 리뷰가 없어요.' : report.summary;
    return ReportCard(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 34),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '이번 달 요약',
            style: ReplyTextStyles.bodySBold.copyWith(
              color: ReplyColors.gray600,
            ),
          ),
          if (headline != null) ...[
            const SizedBox(height: ReplySpacing.s8),
            Text(
              headline,
              style: ReplyTextStyles.bodyMLBold.copyWith(
                color: ReplyColors.black,
              ),
            ),
          ],
          const SizedBox(height: ReplySpacing.s18),
          LayoutBuilder(
            builder: (context, constraints) {
              // 글자를 키우면 세 칸에 담기지 않으므로 세로로 놓는다.
              final compact =
                  constraints.maxWidth <
                  MediaQuery.textScalerOf(context).scale(12) * 18;
              if (compact) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: ReplySpacing.s12,
                  children: stats,
                );
              }
              return Row(
                children: [
                  for (final (index, stat) in stats.indexed) ...[
                    if (index > 0) ...[
                      const SizedBox(
                        width: 1,
                        height: 48,
                        child: ColoredBox(color: ReplyColors.gray100),
                      ),
                    ],
                    Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(
                          left: index == 0 ? 0 : ReplySpacing.s14,
                        ),
                        child: stat,
                      ),
                    ),
                  ],
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.label, this.count, this.previous);
  final String label;
  final int count;
  final int? previous;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: ReplySpacing.s2,
      children: [
        Text(
          label,
          style: ReplyTextStyles.caption.copyWith(color: ReplyColors.gray600),
        ),
        Text(
          '$count',
          style: ReplyTextStyles.titleSBold.copyWith(color: ReplyColors.black),
        ),
        if (previous case final before?)
          Text(
            switch (count - before) {
              0 => '지난달과 같아요',
              > 0 && final diff => '지난달 +$diff',
              final diff => '지난달 $diff',
            },
            style: ReplyTextStyles.caption.copyWith(color: ReplyColors.gray400),
          ),
      ],
    ),
  );
}

class ReportSituationCard extends StatelessWidget {
  const ReportSituationCard({super.key, required this.situations});
  final Map<ReportSituation, int> situations;

  static Color _color(ReportSituation situation) => switch (situation) {
    ReportSituation.praise => ReplyColors.main500,
    ReportSituation.complaint => ReplyColors.warning,
    ReportSituation.request => ReplyColors.gray400,
    ReportSituation.severe => ReplyColors.error,
    ReportSituation.malicious => ReplyColors.gray200,
  };

  @override
  Widget build(BuildContext context) => ReportCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '자주 언급된 카테고리',
          style: ReplyTextStyles.bodySBold.copyWith(color: ReplyColors.gray600),
        ),
        const SizedBox(height: ReplySpacing.s14),
        ClipRRect(
          borderRadius: ReplyRadius.r6,
          child: Row(
            spacing: ReplySpacing.s2,
            children: [
              for (final situation in ReportSituation.values)
                if (situations[situation] case final count? when count > 0)
                  Expanded(
                    flex: count,
                    child: ColoredBox(
                      color: _color(situation),
                      child: const SizedBox(height: 12),
                    ),
                  ),
            ],
          ),
        ),
        const SizedBox(height: ReplySpacing.s8),
        for (final situation in ReportSituation.values)
          ReplyCountRow(
            label: situation.label,
            count: '${situations[situation] ?? 0}건',
            dotColor: _color(situation),
          ),
      ],
    ),
  );
}

class ReportIssueRow extends StatelessWidget {
  const ReportIssueRow({
    super.key,
    required this.rank,
    required this.issue,
    required this.onReviews,
  });
  final int rank;
  final ReportIssue issue;
  final VoidCallback onReviews;

  @override
  Widget build(BuildContext context) {
    final before = issue.previousCount;
    final diff = before == null ? 0 : issue.count - before;
    return ReplyRankRow(
      rank: rank,
      title: issue.label,
      count: '${issue.count}건',
      change: switch (diff) {
        > 0 => ReplyRankChange.increased,
        < 0 => ReplyRankChange.decreased,
        _ => ReplyRankChange.unchanged,
      },
      changeText: before == null
          ? null
          : switch (diff) {
              > 0 => '지난달보다 $diff건 늘었어요',
              < 0 => '지난달보다 ${-diff}건 줄었어요',
              _ => '지난달과 같아요',
            },
      action: ReplyButton.link(label: '리뷰 보기', onPressed: onReviews),
    );
  }
}

class ReportImprovementCard extends StatelessWidget {
  const ReportImprovementCard({
    super.key,
    required this.improvement,
    required this.onAddNotice,
  });
  final ReportImprovement improvement;
  final VoidCallback onAddNotice;

  @override
  Widget build(BuildContext context) => ReportCard(
    padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '고쳐볼 점',
          style: ReplyTextStyles.bodySBold.copyWith(color: ReplyColors.main500),
        ),
        const SizedBox(height: ReplySpacing.s6),
        Text(
          improvement.headline,
          style: ReplyTextStyles.bodyMLBold.copyWith(color: ReplyColors.black),
        ),
        const SizedBox(height: ReplySpacing.s6),
        Text(
          improvement.evidence,
          style: ReplyTextStyles.bodyS.copyWith(color: ReplyColors.gray600),
        ),
        const SizedBox(height: ReplySpacing.s16),
        Container(
          decoration: const BoxDecoration(
            color: ReplyColors.main50,
            borderRadius: ReplyRadius.r14,
          ),
          padding: const EdgeInsets.all(ReplySpacing.s16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                '이렇게 공지해 보면 어떨까요?',
                style: ReplyTextStyles.bodySMedium.copyWith(
                  color: ReplyColors.gray600,
                ),
              ),
              const SizedBox(height: ReplySpacing.s6),
              Text(
                '"${improvement.suggestedNotice}"',
                style: ReplyTextStyles.bodyMBold.copyWith(
                  color: ReplyColors.black,
                ),
              ),
              const SizedBox(height: ReplySpacing.s20),
              ReplyButton.primary(
                label: '공지 추가하기',
                showArrow: true,
                onPressed: onAddNotice,
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class ReportQuote extends StatelessWidget {
  const ReportQuote({super.key, required this.quote});
  final PraiseQuote quote;

  @override
  Widget build(BuildContext context) {
    final date = toKoreaTime(quote.createdAt);
    return ReplyReviewQuote(
      review: quote.review,
      meta: [
        if (quote.rating case final rating?) '별점 $rating점',
        '${date.month}월 ${date.day}일',
      ].join(', '),
    );
  }
}

/// 오류와 빈 상태. 전용 시안이 없어 문구와 배치는 임시안이다.
class ReportMessage extends StatelessWidget {
  const ReportMessage({
    super.key,
    required this.message,
    this.actionLabel,
    this.onAction,
  });
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 64),
    child: Column(
      spacing: ReplySpacing.s16,
      children: [
        Text(
          message,
          textAlign: TextAlign.center,
          style: ReplyTextStyles.bodyM.copyWith(color: ReplyColors.gray600),
        ),
        if (actionLabel case final label?)
          ReplyButton.pill(label: label, onPressed: onAction),
      ],
    ),
  );
}
