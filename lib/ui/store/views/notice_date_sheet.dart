import 'dart:math';

import 'package:flutter/material.dart';

import '../../core/reply_buttons.dart';
import '../../core/reply_icon.dart';
import '../../core/reply_tokens.dart';
import '../view_models/notice_form_view_model.dart';
import 'notice_labels.dart';

const _dimColor = Color(0x73000000);

enum NoticeDateEdge { start, end }

/// 노출 기간을 고르는 시트 (13:13359). 고르지 않고 닫으면 null을 돌려준다.
///
/// edge는 누른 입력칸이다. 그 날짜부터 고르기 시작한다.
/// past를 켜면 오늘부터가 아니라 오늘까지의 날짜를 고른다 (1618:17582).
Future<NoticePeriod?> showNoticeDateSheet(
  BuildContext context, {
  required DateTime today,
  required NoticeDateEdge edge,
  DateTime? start,
  DateTime? end,
  String title = '노출 기간 선택',
  String confirmLabel = '선택 완료',
  bool past = false,
}) => showModalBottomSheet<NoticePeriod>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  barrierColor: _dimColor,
  backgroundColor: ReplyColors.white,
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
  ),
  builder: (_) => NoticeDateSheet(
    today: today,
    edge: edge,
    start: start,
    end: end,
    title: title,
    confirmLabel: confirmLabel,
    past: past,
  ),
);

class NoticeDateSheet extends StatefulWidget {
  const NoticeDateSheet({
    super.key,
    required this.today,
    required this.edge,
    required this.title,
    required this.confirmLabel,
    required this.past,
    this.start,
    this.end,
  });
  final DateTime today;
  final NoticeDateEdge edge;
  final DateTime? start;
  final DateTime? end;
  final String title;
  final String confirmLabel;
  final bool past;

  @override
  State<NoticeDateSheet> createState() => _NoticeDateSheetState();
}

class _NoticeDateSheetState extends State<NoticeDateSheet> {
  static const _bottomInset = 34.0;
  // 5주짜리 달에 시작과 종료 표시가 모두 붙었을 때의 높이.
  static const _calendarMinHeight = 450.0;

  late DateTime _month;
  late DateTime? _start = widget.start;
  late DateTime? _end = widget.end;
  late NoticeDateEdge _edge = widget.edge;

  @override
  void initState() {
    super.initState();
    final date = _edge == NoticeDateEdge.start ? _start : _end ?? _start;
    final shown = date == null || _isBlocked(date) ? widget.today : date;
    _month = DateTime(shown.year, shown.month);
  }

  bool _isBlocked(DateTime date) =>
      widget.past ? date.isAfter(widget.today) : date.isBefore(widget.today);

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
    final start = _start;
    final end = _end;
    final canFinish = start != null && end != null && !_isBlocked(end);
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
          Text(
            widget.title,
            textAlign: TextAlign.center,
            style: ReplyTextStyles.titleSBold.copyWith(
              color: ReplyColors.black,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              ReplySpacing.s20,
              ReplySpacing.s24,
              ReplySpacing.s20,
              0,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: ReplySpacing.s24,
              children: [
                Container(
                  constraints: const BoxConstraints(
                    minHeight: _calendarMinHeight,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: ReplyRadius.r16,
                    border: Border.all(color: ReplyColors.gray900),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(ReplySpacing.s20),
                        child: _PeriodSummary(
                          start: start,
                          end: end,
                          today: widget.today,
                        ),
                      ),
                      const Divider(
                        height: 1,
                        thickness: 1,
                        color: ReplyColors.gray200,
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                          ReplySpacing.s6,
                          ReplySpacing.s14,
                          ReplySpacing.s6,
                          ReplySpacing.s6,
                        ),
                        child: _monthBar(),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: ReplySpacing.s8,
                        ),
                        child: _calendar(),
                      ),
                      const SizedBox(height: ReplySpacing.s4),
                    ],
                  ),
                ),
                ReplyButton.primary(
                  label: widget.confirmLabel,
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

  Widget _monthBar() {
    final thisMonth = DateTime(widget.today.year, widget.today.month);
    final canGoBack = widget.past || _month.isAfter(thisMonth);
    final canGoForward = !widget.past || _month.isBefore(thisMonth);
    return Row(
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
              '${_month.year}.${_month.month}',
              semanticsLabel: '${_month.year}년 ${_month.month}월',
              textAlign: TextAlign.center,
              style: ReplyTextStyles.bodyMLBold.copyWith(
                color: ReplyColors.black,
              ),
            ),
          ),
        ),
        _MonthButton(
          glyph: ReplyGlyph.chevron,
          label: '다음 달',
          onPressed: canGoForward ? () => _moveMonth(1) : null,
        ),
      ],
    );
  }

  Widget _calendar() {
    final leading = _month.weekday % 7;
    final dayCount = DateTime(_month.year, _month.month + 1, 0).day;
    final weekCount = ((leading + dayCount) / 7).ceil();
    return Column(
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
        const SizedBox(height: ReplySpacing.s10),
        for (var week = 0; week < weekCount; week++)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var column = 0; column < 7; column++)
                Expanded(
                  child: _day(week * 7 + column - leading + 1, dayCount),
                ),
            ],
          ),
      ],
    );
  }

  Widget _day(int day, int dayCount) {
    if (day < 1 || day > dayCount) return const SizedBox.shrink();
    final date = DateTime(_month.year, _month.month, day);
    final start = _start;
    final end = _end;
    return _DateCell(
      date: date,
      mark: switch ((start, end)) {
        (final start?, final end?) when start != end => switch (date) {
          _ when date == start => _DateMark.start,
          _ when date == end => _DateMark.end,
          _ when date.isAfter(start) && date.isBefore(end) => _DateMark.range,
          _ => null,
        },
        _ => date == start ? _DateMark.single : null,
      },
      caption: switch (date) {
        _ when start == end => null,
        _ when date == start => '시작',
        _ when date == end => '종료',
        _ => null,
      },
      isToday: date == widget.today,
      onPressed: _isBlocked(date) ? null : () => _select(date),
    );
  }
}

/// 고른 기간과 날수 (901:16941). 다 고르기 전에는 무엇을 고를지 알려 준다.
class _PeriodSummary extends StatelessWidget {
  const _PeriodSummary({
    required this.start,
    required this.end,
    required this.today,
  });

  final DateTime? start;
  final DateTime? end;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    Widget text(String text, Color color, {String? spoken}) => Text(
      text,
      semanticsLabel: spoken,
      style: ReplyTextStyles.bodyMLBold.copyWith(color: color),
    );
    return Semantics(
      liveRegion: true,
      child: Wrap(
        spacing: start == end ? ReplySpacing.s8 : ReplySpacing.s12,
        children: switch ((start, end)) {
          (null, _) => [text('시작하는 날을 골라 주세요', ReplyColors.gray600)],
          (_, null) => [text('끝나는 날을 골라 주세요', ReplyColors.gray600)],
          (final start?, final end?) => [
            text(
              [
                noticeSheetDate(start, today),
                if (start != end) noticeSheetDate(end, today),
              ].join(' ~ '),
              ReplyColors.black,
              // 11.22를 소수로 읽지 않게 한다.
              spoken: noticeDateRange(start, end, today),
            ),
            text('${noticeDayCount(start, end)}일', ReplyColors.main500),
          ],
        },
      ),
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

enum _DateMark { single, start, range, end }

/// 날짜 한 칸 (13:14956). 시작과 끝은 화살표 모양이고 그 사이를 연보라 띠로 잇는다.
class _DateCell extends StatelessWidget {
  const _DateCell({
    required this.date,
    required this.mark,
    required this.caption,
    required this.isToday,
    required this.onPressed,
  });

  static const _boxExtent = 40.0;

  final DateTime date;
  final _DateMark? mark;
  final String? caption;
  final bool isToday;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    // 큰 글자에서도 숫자와 표시가 칸을 벗어나지 않게 한다.
    final textScaler = MediaQuery.textScalerOf(context)
        .clamp(maxScaleFactor: 1.3);
    final isFilled = mark != null && mark != _DateMark.range;
    final style = switch (mark) {
      _DateMark.range => ReplyTextStyles.bodyMMedium,
      null when !isToday => ReplyTextStyles.bodyMMedium,
      _ => ReplyTextStyles.bodyMBold,
    };
    final color = switch (mark) {
      _ when isFilled => ReplyColors.white,
      _ when onPressed == null => ReplyColors.gray200,
      _DateMark.range => ReplyColors.main700,
      _ => isToday ? ReplyColors.main500 : ReplyColors.black,
    };
    return Semantics(
      label: [noticeFullDate(date), if (isToday) '오늘', ?caption].join(', '),
      selected: mark != null,
      enabled: onPressed != null,
      button: true,
      excludeSemantics: true,
      onTap: onPressed,
      child: InkResponse(
        onTap: onPressed,
        radius: _boxExtent / 2,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: ReplySpacing.s4),
          child: Column(
            spacing: ReplySpacing.s4,
            children: [
              CustomPaint(
                painter: _DateMarkPainter(mark),
                child: SizedBox(
                  height: _boxExtent,
                  child: Center(
                    child: Text(
                      '${date.day}',
                      textScaler: textScaler,
                      style: style.copyWith(color: color),
                    ),
                  ),
                ),
              ),
              if (caption case final caption?)
                Text(
                  caption,
                  textScaler: textScaler,
                  style: ReplyTextStyles.caption.copyWith(
                    color: ReplyColors.gray600,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 고른 날짜의 바탕. 화살표 모양은 피그마의 40×40 벡터를 칸 너비에 맞춰 늘린다.
class _DateMarkPainter extends CustomPainter {
  const _DateMarkPainter(this.mark);
  final _DateMark? mark;

  static const _vectorExtent = 40.0;

  /// 칸 너비가 소수일 때 띠 사이에 틈이 보이지 않게 겹치는 폭.
  static const _seam = 0.5;

  @override
  void paint(Canvas canvas, Size size) {
    final mark = this.mark;
    if (mark == null) return;
    final fill = Paint()..color = ReplyColors.main500;
    final band = Paint()..color = ReplyColors.main50;
    final area = Offset.zero & size;
    if (mark == _DateMark.single) {
      canvas.drawCircle(area.center, size.height / 2, fill);
      return;
    }
    if (mark == _DateMark.range) {
      canvas.drawRect(
        Rect.fromLTRB(0, 0, size.width + _seam, size.height),
        band,
      );
      return;
    }
    // 끝나는 날은 시작하는 날을 좌우로 뒤집은 모양이다.
    if (mark == _DateMark.end) {
      canvas
        ..translate(size.width, 0)
        ..scale(-1, 1);
    }
    canvas
      ..drawRect(
        Rect.fromLTRB(size.width / 2, 0, size.width + _seam, size.height),
        band,
      )
      ..scale(size.width / _vectorExtent, size.height / _vectorExtent)
      ..drawPath(
        Path()
          ..moveTo(10, 0)
          ..lineTo(33.3333, 0)
          ..lineTo(40, 20)
          ..lineTo(33.3333, 40)
          ..lineTo(10, 40)
          ..cubicTo(4.475, 40, 0, 34.63, 0, 28)
          ..lineTo(0, 12)
          ..cubicTo(0, 5.37, 4.475, 0, 10, 0)
          ..close(),
        fill,
      );
  }

  @override
  bool shouldRepaint(_DateMarkPainter oldDelegate) => mark != oldDelegate.mark;
}
