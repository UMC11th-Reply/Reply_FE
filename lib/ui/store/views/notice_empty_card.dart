import 'package:flutter/material.dart';

import '../../core/reply_buttons.dart';
import '../../core/reply_tokens.dart';

/// 빈 상태 카드 (13:14751). actionLabel을 주면 버튼을 함께 보여 준다.
class NoticeEmptyCard extends StatelessWidget {
  const NoticeEmptyCard({
    super.key,
    required this.title,
    this.description,
    this.actionLabel,
    this.onAction,
    this.showArrow = false,
  });

  final String title;
  final String? description;
  final String? actionLabel;
  final VoidCallback? onAction;
  final bool showArrow;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.fromLTRB(
      ReplySpacing.s20,
      ReplySpacing.s28,
      ReplySpacing.s20,
      ReplySpacing.s24,
    ),
    decoration: BoxDecoration(
      color: ReplyColors.white,
      borderRadius: ReplyRadius.r16,
      border: Border.all(color: ReplyColors.gray100),
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title,
          textAlign: TextAlign.center,
          style: ReplyTextStyles.bodyMBold.copyWith(color: ReplyColors.black),
        ),
        if (description case final description?) ...[
          const SizedBox(height: ReplySpacing.s6),
          Text(
            description,
            textAlign: TextAlign.center,
            style: ReplyTextStyles.bodyS.copyWith(color: ReplyColors.gray600),
          ),
        ],
        if (actionLabel case final label?) ...[
          const SizedBox(height: ReplySpacing.s20),
          ReplyButton.pill(
            label: label,
            type: ReplyPillType.gray,
            showArrow: showArrow,
            onPressed: onAction,
          ),
        ] else
          const SizedBox(height: ReplySpacing.s14), // 버튼을 숨겨도 남는 간격
      ],
    ),
  );
}
