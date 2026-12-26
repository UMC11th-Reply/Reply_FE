import 'dart:math';

import 'package:flutter/material.dart';

import '../../core/reply_buttons.dart';
import '../../core/reply_icon.dart';
import '../../core/reply_tokens.dart';
import '../view_models/notice_form_view_model.dart';
import 'notice_labels.dart';

const _dimColor = Color(0x73000000);

enum NoticeDateEdge { start, end }

/// 노출 기간을 고르는 시트 (837:16439). 고르지 않고 닫으면 null을 돌려준다.
///
/// edge는 누른 입력칸이다. 그 날짜부터 고르기 시작한다.
Future<NoticePeriod?> showNoticeDateSheet(
  BuildContext context, {
  required DateTime today,
  required NoticeDateEdge edge,
  DateTime? start,
  DateTime? end,
}) => showModalBottomSheet<NoticePeriod>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  barrierColor: _dimColor,
  backgroundColor: ReplyColors.white,
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
  ),
  builder: (_) =>
      NoticeDateSheet(today: today, edge: edge, start: start, end: end),
);

class NoticeDateSheet extends StatefulWidget {
  const NoticeDateSheet({
    super.key,
    required this.today,
    required this.edge,
    this.start,
    this.end,
  });
  final DateTime today;
  final NoticeDateEdge edge;
  final DateTime? start;
  final DateTime? end;

  @override
  State<NoticeDateSheet> createState() => _NoticeDateSheetState();
}

class _NoticeDateSheetState extends State<NoticeDateSheet> {
  static const _bottomInset = 34.0;
  // 날짜 원 사이 간격이 피그마와 같아지는 좌우 여백.
  static const _gridInset = 14.0;

  late DateTime _month;
  late DateTime? _start = widget.start;
  late DateTime? _end = widget.end;
  late NoticeDateEdge _edge = widget.edge;

  @override
  void initState() {
    super.initState();
    final date = _edge == NoticeDateEdge.start ? _start : _end ?? _start;
    final shown = date == null || date.isBefore(widget.today)
        ? widget.today
        : date;
    _month = DateTime(shown.year, shown.month);
  }

  /// 시작하는 날을 고르면 이어서 끝나는 날을 고른다.
  /// 끝나는 날로 시작하는 날보다 앞을 누르면 그날을 새 시작하는 날로 본다.
  void _select(DateTime date) => setState(() {
    final start = _start;
    if (_edge == NoticeDateEdge.end && start != null && !date.isBefore(start)) {
      _end = date;
      return;
    }
    if (_edge == NoticeDateEdge.end || (_end?.isBefore(date) ?? false)) {
      _end = null;
    }
    _start = date;
    _edge = NoticeDateEdge.end;
  });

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
    final start = _start;
    final end = _end;
    final canFinish =
        start != null && end != null && !end.isBefore(widget.today);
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
          Padding(
            padding: const EdgeInsets.fromLTRB(
              ReplySpacing.s20,
              ReplySpacing.s14,
              ReplySpacing.s20,
              0,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: ReplySpacing.s8,
              children: [
                Semantics(
                  liveRegion: true,
                  child: Text(
                    switch ((start, end)) {
                      (null, _) => '시작하는 날을 골라 주세요',
                      (_, null) => '끝나는 날을 골라 주세요',
                      (final start?, final end?) =>
                        '${noticeDateRange(start, end, widget.today)}'
                            ' · ${noticeDayCount(start, end)}일',
                    },
                    textAlign: TextAlign.center,
                    style: ReplyTextStyles.bodySBold.copyWith(
                      color: ReplyColors.main500,
                    ),
                  ),
                ),
                ReplyButton.primary(
                  label: '선택 완료',
                  onPressed: canFinish
                      ? () => Navigator.pop(context, (start: start, end: end))
                      : null,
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
      isSelected: date == _start || date == _end,
      isInRange: switch ((_start, _end)) {
        (final start?, final end?) => date.isAfter(start) && date.isBefore(end),
        _ => false,
      },
      isToday: date == widget.today,
      onPressed: date.isBefore(widget.today) ? null : () => _select(date),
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

/// 날짜 한 칸. 양 끝 날은 보라 원, 그 사이는 연보라 칸, 지난 날은 흐리게 보여 준다.
class _DateCell extends StatelessWidget {
  const _DateCell({
    required this.date,
    required this.isSelected,
    required this.isInRange,
    required this.isToday,
    required this.onPressed,
  });

  static const _touchExtent = 44.0;
  static const _circleExtent = 40.0;
  static const _rangeColor = Color(0xFFEDEBFC);

  final DateTime date;
  final bool isSelected;
  final bool isInRange;
  final bool isToday;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '${noticeFullDate(date)}${isToday ? ', 오늘' : ''}',
    selected: isSelected || isInRange,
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
              color: switch ((isSelected, isInRange)) {
                (true, _) => ReplyColors.main500,
                (_, true) => _rangeColor,
                _ => null,
              },
              shape: isInRange && !isSelected
                  ? BoxShape.rectangle
                  : BoxShape.circle,
            ),
            child: Text(
              '${date.day}',
              // 큰 글자에서도 숫자가 원을 벗어나지 않게 한다.
              textScaler: MediaQuery.textScalerOf(context)
                  .clamp(maxScaleFactor: 1.3),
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
