import 'dart:math';

import 'package:flutter/material.dart';

import '../../core/reply_icon.dart';
import '../../core/reply_tokens.dart';
import 'notice_labels.dart';

const _dimColor = Color(0x73000000);

/// 끝나는 날을 고르는 시트. 고르지 않고 닫으면 null을 돌려준다.
Future<DateTime?> showNoticeDateSheet(
  BuildContext context, {
  required DateTime today,
  DateTime? selected,
}) => showModalBottomSheet<DateTime>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  barrierColor: _dimColor,
  backgroundColor: ReplyColors.white,
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
  ),
  builder: (_) => NoticeDateSheet(today: today, selected: selected),
);

class NoticeDateSheet extends StatefulWidget {
  const NoticeDateSheet({super.key, required this.today, this.selected});
  final DateTime today;
  final DateTime? selected;

  @override
  State<NoticeDateSheet> createState() => _NoticeDateSheetState();
}

class _NoticeDateSheetState extends State<NoticeDateSheet> {
  static const _bottomInset = 34.0;
  // 날짜 원 사이 간격이 피그마와 같아지는 좌우 여백.
  static const _gridInset = 14.0;

  late DateTime _month;

  @override
  void initState() {
    super.initState();
    final selected = widget.selected;
    final start = selected == null || selected.isBefore(widget.today)
        ? widget.today
        : selected;
    _month = DateTime(start.year, start.month);
  }

  void _moveMonth(int offset) =>
      setState(() => _month = DateTime(_month.year, _month.month + offset));

  @override
  Widget build(BuildContext context) {
    final leading = _month.weekday % 7;
    final dayCount = DateTime(_month.year, _month.month + 1, 0).day;
    final weekCount = ((leading + dayCount) / 7).ceil();
    final canGoBack = _month.isAfter(
      DateTime(widget.today.year, widget.today.month),
    );
    return SingleChildScrollView(
      padding: EdgeInsets.only(
        bottom: max(MediaQuery.paddingOf(context).bottom, _bottomInset),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Padding(
            padding: EdgeInsets.only(
              top: ReplySpacing.s10,
              bottom: ReplySpacing.s14,
            ),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: ReplyColors.gray200,
                borderRadius: BorderRadius.all(Radius.circular(2)),
              ),
              child: SizedBox(width: 36, height: 4),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: ReplySpacing.s14),
            child: Row(
              children: [
                _MonthButton(
                  glyph: ReplyGlyph.back,
                  label: '이전 달',
                  onPressed: canGoBack ? () => _moveMonth(-1) : null,
                ),
                Expanded(
                  child: Semantics(
                    liveRegion: true,
                    child: Text(
                      '${_month.year}년 ${_month.month}월',
                      textAlign: TextAlign.center,
                      style: ReplyTextStyles.bodyMBold.copyWith(
                        color: ReplyColors.black,
                      ),
                    ),
                  ),
                ),
                _MonthButton(
                  glyph: ReplyGlyph.chevron,
                  label: '다음 달',
                  onPressed: () => _moveMonth(1),
                ),
              ],
            ),
          ),
          const SizedBox(height: ReplySpacing.s8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: _gridInset),
            child: Column(
              children: [
                ExcludeSemantics(
                  child: Row(
                    children: [
                      for (final weekday in noticeWeekdays)
                        Expanded(
                          child: Text(
                            weekday,
                            textAlign: TextAlign.center,
                            style: ReplyTextStyles.caption.copyWith(
                              color: ReplyColors.gray400,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: ReplySpacing.s8),
                for (var week = 0; week < weekCount; week++)
                  Row(
                    children: [
                      for (var column = 0; column < 7; column++)
                        Expanded(
                          child: _day(
                            week * 7 + column - leading + 1,
                            dayCount,
                          ),
                        ),
                    ],
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _day(int day, int dayCount) {
    if (day < 1 || day > dayCount) return const SizedBox.shrink();
    final date = DateTime(_month.year, _month.month, day);
    return _DateCell(
      date: date,
      isSelected: date == widget.selected,
      isToday: date == widget.today,
      onPressed: date.isBefore(widget.today)
          ? null
          : () => Navigator.pop(context, date),
    );
  }
}

class _MonthButton extends StatelessWidget {
  const _MonthButton({
    required this.glyph,
    required this.label,
    required this.onPressed,
  });

  final ReplyGlyph glyph;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: label,
    onPressed: onPressed,
    padding: EdgeInsets.zero,
    style: IconButton.styleFrom(
      fixedSize: const Size.square(44),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    ),
    icon: ReplyIcon(
      glyph,
      color: onPressed == null ? ReplyColors.gray200 : ReplyColors.black,
    ),
  );
}

/// 날짜 한 칸 (13:14956). 오늘은 보라 글자, 고른 날은 보라 원, 지난 날은 흐리게.
class _DateCell extends StatelessWidget {
  const _DateCell({
    required this.date,
    required this.isSelected,
    required this.isToday,
    required this.onPressed,
  });

  static const _touchExtent = 44.0;
  static const _circleExtent = 40.0;

  final DateTime date;
  final bool isSelected;
  final bool isToday;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '${noticeFullDate(date)}${isToday ? ', 오늘' : ''}',
    selected: isSelected,
    enabled: onPressed != null,
    button: true,
    excludeSemantics: true,
    onTap: onPressed,
    child: InkResponse(
      onTap: onPressed,
      radius: _circleExtent / 2,
      child: SizedBox(
        height: _touchExtent,
        child: Center(
          child: Container(
            width: _circleExtent,
            height: _circleExtent,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: isSelected ? ReplyColors.main500 : null,
              shape: BoxShape.circle,
            ),
            child: Text(
              '${date.day}',
              style:
                  (isSelected || isToday
                          ? ReplyTextStyles.bodyMBold
                          : ReplyTextStyles.bodyMMedium)
                      .copyWith(
                        color: switch ((onPressed, isSelected, isToday)) {
                          (null, _, _) => ReplyColors.gray200,
                          (_, true, _) => ReplyColors.white,
                          (_, _, true) => ReplyColors.main500,
                          _ => ReplyColors.black,
                        },
                      ),
            ),
          ),
        ),
      ),
    ),
  );
}
