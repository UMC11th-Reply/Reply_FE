import 'package:flutter/material.dart';

import '../core/reply_tokens.dart';

/// 온보딩에서 쓰는 원형 체크. 좌표는 Figma의 24×24 원본을 그대로 옮겼다.
class OnboardingCheck extends StatelessWidget {
  /// 약관 동의처럼 켜고 끄는 체크.
  const OnboardingCheck({super.key, required bool checked, this.size = 24})
    : fill = checked ? ReplyColors.main500 : ReplyColors.white,
      border = checked ? null : const Color(0xFFD9DADD),
      mark = checked ? ReplyColors.white : const Color(0xFFD9DADD);

  /// 이미 끝낸 단계를 보여 주는 체크.
  const OnboardingCheck.done({super.key})
    : size = 24,
      fill = const Color(0xFFEFEBFF),
      border = null,
      mark = ReplyColors.main500;

  final double size;
  final Color fill;
  final Color? border;
  final Color mark;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: _CheckPainter(fill: fill, border: border, mark: mark),
  );
}

class _CheckPainter extends CustomPainter {
  const _CheckPainter({
    required this.fill,
    required this.border,
    required this.mark,
  });

  final Color fill;
  final Color? border;
  final Color mark;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 24;
    final center = size.center(Offset.zero);
    canvas.drawCircle(center, 11 * scale, Paint()..color = fill);
    if (border case final border?) {
      canvas.drawCircle(
        center,
        11 * scale,
        Paint()
          ..color = border
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5,
      );
    }
    canvas.drawPath(
      Path()
        ..moveTo(7.5 * scale, 12.3 * scale)
        ..lineTo(10.5 * scale, 15.3 * scale)
        ..lineTo(16.5 * scale, 9 * scale),
      Paint()
        ..color = mark
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_CheckPainter oldDelegate) =>
      fill != oldDelegate.fill ||
      border != oldDelegate.border ||
      mark != oldDelegate.mark;
}
