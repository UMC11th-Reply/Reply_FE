import 'package:flutter/material.dart';

import '../../core/reply_tokens.dart';
import 'notice_switch.dart';

/// 제목, 설명, 스위치가 있는 줄 (109:12731). 줄 전체를 눌러 켜고 끈다.
class NoticeToggleRow extends StatelessWidget {
  const NoticeToggleRow({
    super.key,
    required this.title,
    required this.description,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String description;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Material(
      color: ReplyColors.white,
      borderRadius: ReplyRadius.r18,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => onChanged(!value),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: ReplySpacing.s20,
            vertical: ReplySpacing.s18,
          ),
          child: Row(
            spacing: ReplySpacing.s16,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: ReplySpacing.s4,
                  children: [
                    Text(
                      title,
                      style: ReplyTextStyles.bodyMBold.copyWith(
                        color: ReplyColors.black,
                      ),
                    ),
                    Text(
                      description,
                      style: ReplyTextStyles.bodyS.copyWith(
                        color: ReplyColors.gray600,
                      ),
                    ),
                  ],
                ),
              ),
              NoticeSwitch(value: value, onChanged: onChanged),
            ],
          ),
        ),
      ),
    ),
  );
}
