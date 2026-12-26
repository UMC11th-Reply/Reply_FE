import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/services/feedback_image_picker.dart';
import '../../../domain/models/feedback.dart';
import '../../core/reply_icon.dart';
import '../../core/reply_tokens.dart';

final screenshotPickerProvider = Provider<Future<Uint8List?> Function()>(
  (ref) => pickFeedbackScreenshot,
);

class FeedbackAttachments extends StatelessWidget {
  const FeedbackAttachments({
    super.key,
    required this.images,
    required this.onAdd,
    required this.onDelete,
  });
  final List<Uint8List> images;
  final VoidCallback onAdd;
  final ValueChanged<Uint8List> onDelete;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: ReplySpacing.s8,
    runSpacing: ReplySpacing.s8,
    children: [
      for (final (index, bytes) in images.indexed)
        SizedBox.square(
          dimension: 72,
          child: Stack(
            fit: StackFit.expand,
            children: [
              ClipRRect(
                borderRadius: ReplyRadius.r12,
                child: Image.memory(
                  bytes,
                  fit: BoxFit.cover,
                  semanticLabel: '스크린샷 ${index + 1}',
                ),
              ),
              Align(
                alignment: Alignment.topRight,
                child: IconButton(
                  tooltip: '스크린샷 ${index + 1} 삭제',
                  onPressed: () => onDelete(bytes),
                  style: IconButton.styleFrom(
                    backgroundColor: ReplyColors.black,
                    minimumSize: const Size.square(28),
                    padding: EdgeInsets.zero,
                  ),
                  icon: const ReplyIcon(
                    ReplyGlyph.close,
                    color: ReplyColors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
      if (images.isEmpty)
        Semantics(
          button: true,
          label: '방금 캡처한 사진 직접 선택',
          excludeSemantics: true,
          child: InkWell(
            onTap: onAdd,
            borderRadius: ReplyRadius.r12,
            child: Container(
              width: 72,
              height: 72,
              alignment: Alignment.bottomCenter,
              padding: const EdgeInsets.only(bottom: 6),
              decoration: const BoxDecoration(
                color: ReplyColors.gray200,
                borderRadius: ReplyRadius.r12,
              ),
              child: Text(
                '방금 캡처',
                textAlign: TextAlign.center,
                style: ReplyTextStyles.captionBold.copyWith(
                  color: ReplyColors.white,
                ),
              ),
            ),
          ),
        ),
      if (images.length < FeedbackDraft.imageLimit)
        Semantics(
          button: true,
          label: '스크린샷 추가',
          excludeSemantics: true,
          child: InkWell(
            onTap: onAdd,
            borderRadius: ReplyRadius.r12,
            child: CustomPaint(
              painter: const _DashedBorder(),
              child: SizedBox.square(
                dimension: 72,
                child: Center(
                  child: Text(
                    '+',
                    style: ReplyTextStyles.bodyMLBold.copyWith(
                      color: ReplyColors.gray400,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
    ],
  );
}

class _DashedBorder extends CustomPainter {
  const _DashedBorder();

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..addRRect(ReplyRadius.r12.toRRect((Offset.zero & size).deflate(.5)));
    final paint = Paint()
      ..color = ReplyColors.gray200
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke;
    final outline = path.computeMetrics().first;
    for (double start = 0; start < outline.length; start += 8) {
      canvas.drawPath(outline.extractPath(start, start + 4), paint);
    }
  }

  @override
  bool shouldRepaint(_DashedBorder oldDelegate) => false;
}
