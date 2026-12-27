import 'package:flutter/material.dart';

import '../../../domain/models/store_notice.dart';
import '../../core/reply_tokens.dart';

/// 공지 상태와 '모든 답글에'를 알리는 작은 표시 (889:16178).
class NoticeTag extends StatelessWidget {
  NoticeTag.status(NoticeStatus status, {super.key})
    : label = status.label,
      _color = status == NoticeStatus.ended
          ? ReplyColors.gray400
          : ReplyColors.white,
      _background = switch (status) {
        NoticeStatus.ongoing => ReplyColors.main500,
        NoticeStatus.scheduled => ReplyColors.main300,
        NoticeStatus.ended => ReplyColors.gray100,
      };

  NoticeTag.everyReply({super.key})
    : label = NoticeInsertion.everyReply.label,
      _color = ReplyColors.warning,
      _background = ReplyColors.warningLight;

  final String label;
  final Color _color;
  final Color _background;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(
      horizontal: ReplySpacing.s6,
      vertical: ReplySpacing.s2,
    ),
    decoration: BoxDecoration(color: _background, borderRadius: ReplyRadius.r4),
    child: Text(
      label,
      style: ReplyTextStyles.captionBold.copyWith(color: _color),
    ),
  );
}
