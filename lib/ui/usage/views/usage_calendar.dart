import 'package:flutter/material.dart';

import '../../../domain/models/reply_usage.dart';
import '../../core/reply_buttons.dart';
import '../../core/reply_tokens.dart';

const _weekdays = ['일', '월', '화', '수', '목', '금', '토'];

/// 이번 달 날짜별 사용 기록. 많이 쓴 날일수록 진하게 칠한다.
class UsageCalendar extends StatelessWidget {
  const UsageCalendar({
    super.key,
    required this.usage,
    required this.onShowReplies,
  });

  static const _weekdayHeight = 20.0;

  final ReplyUsage usage;
  final VoidCallback onShowReplies;

  @override
  Widget build(BuildContext context) {
    final today = usage.today;
    final leading = DateTime(today.year, today.month).weekday % 7;
    final dayCount = DateTime(today.year, today.month + 1, 0).day;
    final weekCount = ((leading + dayCount) / 7).ceil();
    return Container(
      padding: const EdgeInsets.fromLTRB(
        ReplySpacing.s16,
        ReplySpacing.s20,
        ReplySpacing.s16,
        ReplySpacing.s8,
      ),
      decoration: const BoxDecoration(
        color: ReplyColors.white,
        borderRadius: ReplyRadius.r18,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: ReplySpacing.s4),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              runSpacing: ReplySpacing.s8,
              children: [
                Text(
                  '${today.month}월 사용 기록',
                  style: ReplyTextStyles.bodyMBold.copyWith(
                    color: ReplyColors.black,
                  ),
                ),
                const _Legend(),
              ],
            ),
          ),
          const SizedBox(height: ReplySpacing.s14),
          ExcludeSemantics(
            child: Row(
              children: [
                for (final weekday in _weekdays)
                  Expanded(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        minHeight: _weekdayHeight,
                      ),
                      child: Text(
                        weekday,
                        textAlign: TextAlign.center,
                        style: ReplyTextStyles.caption.copyWith(
                          color: ReplyColors.gray400,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          for (var week = 0; week < weekCount; week++)
            Padding(
              padding: const EdgeInsets.only(top: ReplySpacing.s6),
              child: Row(
                children: [
                  for (var column = 0; column < 7; column++)
                    Expanded(
                      child: switch (week * 7 + column - leading + 1) {
                        final day when day >= 1 && day <= dayCount => _DayCell(
                          month: today.month,
                          day: day,
                          count: usage.dailyCounts[day] ?? 0,
                          today: today.day,
                        ),
                        _ => const SizedBox.shrink(),
                      },
                    ),
                ],
              ),
            ),
          const SizedBox(height: ReplySpacing.s14),
          const Divider(height: 1, thickness: 1, color: ReplyColors.gray100),
          const SizedBox(height: ReplySpacing.s4),
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: ReplyButton.link(
                label: '만든 답글 모두 보기',
                onPressed: onShowReplies,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 0회는 null, 3회부터는 같은 색이다.
Color? _levelColor(int count) => switch (count) {
  <= 0 => null,
  1 => ReplyColors.main100,
  2 => ReplyColors.main300,
  _ => ReplyColors.main500,
};

class _Legend extends StatelessWidget {
  const _Legend();

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    spacing: ReplySpacing.s8,
    children: [
      const _LegendItem(label: '오늘', semanticLabel: '오늘은 테두리로 표시'),
      _LegendItem(label: '1', color: _levelColor(1), semanticLabel: '1회'),
      _LegendItem(label: '2', color: _levelColor(2), semanticLabel: '2회'),
      _LegendItem(label: '3+', color: _levelColor(3), semanticLabel: '3회 이상'),
    ],
  );
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({
    required this.label,
    required this.semanticLabel,
    this.color,
  });

  static const _extent = 10.0;
  static const _gap = 3.0;

  final String label;
  final String semanticLabel;
  final Color? color;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    spacing: _gap,
    children: [
      Container(
        width: _extent,
        height: _extent,
        decoration: BoxDecoration(
          color: color,
          borderRadius: const BorderRadius.all(Radius.circular(3)),
          border: color == null
              ? Border.all(color: ReplyColors.black, width: 1.5)
              : null,
        ),
      ),
      Text(
        label,
        semanticsLabel: semanticLabel,
        style: ReplyTextStyles.caption.copyWith(color: ReplyColors.gray600),
      ),
    ],
  );
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.month,
    required this.day,
    required this.count,
    required this.today,
  });

  static const _extent = 40.0;

  final int month;
  final int day;
  final int count;
  final int today;

  @override
  Widget build(BuildContext context) {
    final isToday = day == today;
    final isFuture = day > today;
    return Semantics(
      label: [
        '$month월 $day일',
        if (isToday) '오늘',
        if (!isFuture) '$count회 사용',
      ].join(', '),
      excludeSemantics: true,
      child: Center(
        child: Container(
          width: _extent,
          height: _extent,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: _levelColor(count),
            borderRadius: ReplyRadius.r12,
            border: isToday
                ? Border.all(color: ReplyColors.black, width: 2)
                : null,
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              '$day',
              style:
                  (count > 0
                          ? ReplyTextStyles.bodySBold
                          : ReplyTextStyles.bodySMedium)
                      .copyWith(
                        color: switch (count) {
                          _ when isFuture => ReplyColors.gray200,
                          <= 0 => ReplyColors.gray600,
                          1 => ReplyColors.black,
                          _ => ReplyColors.white,
                        },
                      ),
            ),
          ),
        ),
      ),
    );
  }
}
