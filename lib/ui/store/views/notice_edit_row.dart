import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../../core/reply_tokens.dart';

/// 공지 편집 목록 한 줄 (13:14859).
///
/// 왼쪽으로 밀면 손잡이 대신 [삭제]가 나오고, 오른쪽으로 밀면 돌아온다.
class NoticeEditRow extends StatefulWidget {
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

  final int index;
  final String content;
  final String period;
  final bool isPinned;
  final bool isSwiped;
  final VoidCallback onTap;
  final ValueChanged<bool> onSwiped;
  final VoidCallback onDelete;

  @override
  State<NoticeEditRow> createState() => _NoticeEditRowState();
}

class _NoticeEditRowState extends State<NoticeEditRow> {
  static const _deleteWidth = 72.0;
  static const _iconExtent = 24.0;
  static const _swipeVelocity = 100.0;
  static const _swipeDuration = Duration(milliseconds: 200);

  /// 손가락을 따라 드러난 [삭제]의 너비. 밀고 있지 않으면 null이다.
  double? _dragWidth;

  double get _width => _dragWidth ?? (widget.isSwiped ? _deleteWidth : 0);

  void _drag(DragUpdateDetails details) => setState(
    () => _dragWidth = (_width - details.delta.dx).clamp(0, _deleteWidth),
  );

  // 빠르게 밀면 방향으로, 천천히 밀면 절반을 넘겼는지로 정한다.
  void _endDrag(DragEndDetails details) {
    final velocity = details.primaryVelocity ?? 0;
    final open = velocity.abs() > _swipeVelocity
        ? velocity < 0
        : _width > _deleteWidth / 2;
    setState(() => _dragWidth = null);
    widget.onSwiped(open);
  }

  @override
  Widget build(BuildContext context) => Material(
    color: ReplyColors.white,
    child: GestureDetector(
      onHorizontalDragUpdate: _drag,
      onHorizontalDragEnd: _endDrag,
      onHorizontalDragCancel: () => setState(() => _dragWidth = null),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.isSwiped)
              const SizedBox(width: ReplySpacing.s20)
            else
              ReorderableDelayedDragStartListener(
                index: widget.index,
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
                  const CustomSemanticsAction(label: '삭제'): widget.onDelete,
                },
                child: InkWell(
                  onTap: widget.isSwiped
                      ? () => widget.onSwiped(false)
                      : widget.onTap,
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
                                widget.content,
                                style: ReplyTextStyles.bodyMMedium.copyWith(
                                  color: ReplyColors.black,
                                ),
                              ),
                              Text(
                                widget.period,
                                style: ReplyTextStyles.caption.copyWith(
                                  color: ReplyColors.gray400,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (widget.isPinned && !widget.isSwiped)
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
              duration: _dragWidth == null ? _swipeDuration : Duration.zero,
              curve: Curves.easeOut,
              width: _width,
              child: _width > 0
                  ? TextButton(
                      onPressed: widget.onDelete,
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
