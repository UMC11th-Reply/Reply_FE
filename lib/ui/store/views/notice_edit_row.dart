import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../../core/reply_tokens.dart';

/// 공지 편집 목록 한 줄 (13:14859).
///
/// 왼쪽으로 밀면 손잡이 대신 [삭제]가 나오고, 오른쪽으로 밀면 돌아온다.
class NoticeEditRow extends StatelessWidget {
  const NoticeEditRow({
    super.key,
    required this.index,
    required this.content,
    required this.period,
    required this.isPinned,
    required this.isSwiped,
    required this.onTap,
    required this.onSwiped,
    required this.onDelete,
  });

  static const _deleteWidth = 72.0;
  static const _iconExtent = 24.0;
  static const _swipeVelocity = 100.0;
  static const _swipeDuration = Duration(milliseconds: 200);

  final int index;
  final String content;
  final String period;
  final bool isPinned;
  final bool isSwiped;
  final VoidCallback onTap;
  final ValueChanged<bool> onSwiped;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) => Material(
    color: ReplyColors.white,
    child: GestureDetector(
      onHorizontalDragEnd: (details) {
        final velocity = details.primaryVelocity ?? 0;
        if (velocity.abs() > _swipeVelocity) onSwiped(velocity < 0);
      },
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (isSwiped)
              const SizedBox(width: ReplySpacing.s20)
            else
              ReorderableDelayedDragStartListener(
                index: index,
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: ReplySpacing.s12),
                  child: Image(
                    image: AssetImage('assets/ui/drag.png'),
                    width: _iconExtent,
                    height: _iconExtent,
                    semanticLabel: '순서 바꾸기',
                  ),
                ),
              ),
            Expanded(
              child: Semantics(
                button: true,
                customSemanticsActions: {
                  const CustomSemanticsAction(label: '삭제'): onDelete,
                },
                child: InkWell(
                  onTap: isSwiped ? () => onSwiped(false) : onTap,
                  child: Row(
                    children: [
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            vertical: ReplySpacing.s14,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            spacing: ReplySpacing.s2,
                            children: [
                              Text(
                                content,
                                style: ReplyTextStyles.bodyMMedium.copyWith(
                                  color: ReplyColors.black,
                                ),
                              ),
                              Text(
                                period,
                                style: ReplyTextStyles.caption.copyWith(
                                  color: ReplyColors.gray400,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (isPinned && !isSwiped)
                        const Padding(
                          padding: EdgeInsets.only(left: ReplySpacing.s12),
                          child: Image(
                            image: AssetImage('assets/ui/pin.png'),
                            width: _iconExtent,
                            height: _iconExtent,
                            semanticLabel: '맨 위에 고정됨',
                          ),
                        ),
                      const SizedBox(width: ReplySpacing.s16),
                    ],
                  ),
                ),
              ),
            ),
            AnimatedContainer(
              duration: _swipeDuration,
              curve: Curves.easeOut,
              width: isSwiped ? _deleteWidth : 0,
              child: isSwiped
                  ? TextButton(
                      onPressed: onDelete,
                      style: TextButton.styleFrom(
                        padding: EdgeInsets.zero,
                        backgroundColor: ReplyColors.error,
                        foregroundColor: ReplyColors.white,
                        shape: const RoundedRectangleBorder(),
                        textStyle: ReplyTextStyles.bodySBold,
                      ),
                      child: const Text('삭제', softWrap: false),
                    )
                  : null,
            ),
          ],
        ),
      ),
    ),
  );
}
