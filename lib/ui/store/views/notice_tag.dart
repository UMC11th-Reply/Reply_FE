import 'package:flutter/material.dart';

import '../../../domain/models/store_notice.dart';
import '../../core/reply_tokens.dart';

/// 공지 상태와 '모든 답글에'를 알리는 작은 표시 (839:17034).
class NoticeTag extends StatelessWidget {
  NoticeTag.status(NoticeStatus status, {super.key})
    : label = status.label,
      _color = status == NoticeStatus.ended
          ? ReplyColors.gray800
          : ReplyColors.main500,
      _background = switch (status) {
        NoticeStatus.ongoing => ReplyColors.main50,
        NoticeStatus.scheduled => null,
        NoticeStatus.ended => ReplyColors.gray100,
      };

  NoticeTag.everyReply({super.key})
    : label = NoticeInsertion.everyReply.label,
      _color = ReplyColors.main500,
      _background = null;

  final String label;
  final Color _color;

  /// null이면 바탕 없이 테두리만 그린다.
  final Color? _background;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(
      horizontal: ReplySpacing.s6,
      vertical: ReplySpacing.s2,
    ),
    decoration: BoxDecoration(
      color: _background,
      borderRadius: ReplyRadius.r4,
      border: _background == null ? Border.all(color: _color) : null,
    ),
    child: Text(label, style: ReplyTextStyles.caption.copyWith(color: _color)),
  );
}
