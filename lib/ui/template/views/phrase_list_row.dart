import 'package:flutter/material.dart';

import '../../core/reply_tokens.dart';
import 'phrase_card.dart';

/// 문구 목록 한 줄 (1922:19504).
///
/// 왼쪽으로 밀면 줄 전체가 밀리며 [삭제]가 나오고, 오른쪽으로 밀거나 줄을 누르면 돌아온다.
/// 미는 기준과 [삭제] 모양은 공지 목록의 NoticeEditRow와 같다.
class PhraseListRow extends StatefulWidget {
  const PhraseListRow({
    super.key,
    required this.index,
    required this.text,
    required this.isSwiped,
    required this.onTap,
    required this.onSwiped,
    required this.onDelete,
  });

  final int index;
  final String text;
  final bool isSwiped;
  final VoidCallback onTap;
  final ValueChanged<bool> onSwiped;
  final VoidCallback onDelete;

  @override
  State<PhraseListRow> createState() => _PhraseListRowState();
}

class _PhraseListRowState extends State<PhraseListRow> {
  static const _deleteWidth = 72.0;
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

  void _close() => widget.onSwiped(false);

  Widget _content() => Row(
    children: [
      Expanded(
        child: Semantics(
          // 여기에 [삭제] 동작을 더하면 목록이 붙이는 순서 이동 동작이 이름 없는 항목으로 갈라진다.
          // 음성 안내에서는 문구를 눌러 연 입력칸에서 지운다.
          button: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: widget.isSwiped ? _close : widget.onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                ReplySpacing.s20,
                ReplySpacing.s14,
                0,
                ReplySpacing.s14,
              ),
              child: Text(
                widget.text,
                style: ReplyTextStyles.bodyM.copyWith(color: ReplyColors.black),
              ),
            ),
          ),
        ),
      ),
      PhraseDragHandle(
        index: widget.index,
        enabled: !widget.isSwiped,
        padding: const EdgeInsets.fromLTRB(
          ReplySpacing.s12,
          ReplySpacing.s14,
          ReplySpacing.s16,
          ReplySpacing.s14,
        ),
      ),
    ],
  );

  Widget _deleteButton() => IgnorePointer(
    // 닫히는 중에 스쳐 눌러도 지워지지 않게 한다.
    ignoring: !widget.isSwiped,
    child: TextButton(
      onPressed: widget.onDelete,
      style: TextButton.styleFrom(
        padding: EdgeInsets.zero,
        backgroundColor: ReplyColors.error,
        foregroundColor: ReplyColors.white,
        shape: const RoundedRectangleBorder(),
        textStyle: ReplyTextStyles.bodySBold,
      ),
      child: const FittedBox(
        fit: BoxFit.scaleDown,
        child: Text('삭제', softWrap: false),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => GestureDetector(
    excludeFromSemantics: true,
    onTap: widget.isSwiped ? _close : null,
    onHorizontalDragUpdate: _drag,
    onHorizontalDragEnd: _endDrag,
    onHorizontalDragCancel: () => setState(() => _dragWidth = null),
    child: ClipRRect(
      // 카드의 첫 줄이면 [삭제]도 카드 모서리를 따른다. 마지막은 늘 [문구 추가] 줄이다.
      borderRadius: widget.index == 0
          ? BorderRadius.vertical(top: ReplyRadius.r16.topLeft)
          : BorderRadius.zero,
      child: TweenAnimationBuilder(
        tween: Tween<double>(end: _width),
        duration: _dragWidth == null ? _swipeDuration : Duration.zero,
        curve: Curves.easeOut,
        child: _content(),
        builder: (context, width, content) => Stack(
          children: [
            Transform.translate(offset: Offset(-width, 0), child: content),
            if (width > 0)
              Positioned(
                top: 0,
                bottom: 0,
                right: width - _deleteWidth,
                width: _deleteWidth,
                child: _deleteButton(),
              ),
          ],
        ),
      ),
    ),
  );
}
