import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';

import '../../core/reply_tokens.dart';

/// 왼쪽으로 밀면 줄 전체가 밀리며 [삭제]가 나오고, 오른쪽으로 밀면 돌아온다 (1665:18111).
///
/// 미는 기준과 [삭제] 모양은 문구 목록의 PhraseListRow와 같다.
class SwipeToDelete extends StatefulWidget {
  const SwipeToDelete({
    super.key,
    required this.isSwiped,
    required this.onSwiped,
    required this.onDelete,
    required this.child,
  });

  final bool isSwiped;
  final ValueChanged<bool> onSwiped;
  final VoidCallback onDelete;
  final Widget child;

  @override
  State<SwipeToDelete> createState() => _SwipeToDeleteState();
}

class _SwipeToDeleteState extends State<SwipeToDelete> {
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
    onHorizontalDragUpdate: _drag,
    onHorizontalDragEnd: _endDrag,
    onHorizontalDragCancel: () => setState(() => _dragWidth = null),
    child: ClipRect(
      child: TweenAnimationBuilder(
        tween: Tween<double>(end: _width),
        duration: _dragWidth == null ? _swipeDuration : Duration.zero,
        curve: Curves.easeOut,
        // 음성 안내에서는 밀지 않고 지울 수 있게 한다.
        child: Semantics(
          customSemanticsActions: {
            const CustomSemanticsAction(label: '삭제'): widget.onDelete,
          },
          child: widget.child,
        ),
        builder: (context, width, child) => Stack(
          children: [
            Transform.translate(offset: Offset(-width, 0), child: child),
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
