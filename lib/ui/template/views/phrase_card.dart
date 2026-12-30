import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../core/reply_tokens.dart';

/// 카테고리와 문구를 묶어 보여 주는 흰 카드. 안쪽 목록은 손잡이로 순서를 바꾼다.
class PhraseCard extends StatefulWidget {
  const PhraseCard({
    super.key,
    required this.itemCount,
    required this.itemBuilder,
    required this.onReorder,
    this.onReorderStart,
    this.footer,
  });

  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;

  /// newIndex는 옮길 항목을 뺀 목록에서의 위치다.
  final ReorderCallback onReorder;
  final VoidCallback? onReorderStart;

  /// 순서를 바꿀 수 없는 마지막 줄.
  final Widget? footer;

  @override
  State<PhraseCard> createState() => _PhraseCardState();
}

/// Flutter는 놓은 줄이 제자리로 들어가는 애니메이션이 끝나야 새 순서를 알리고 끌던 줄을 지운다.
/// 그 전에 화면이 가려지면 애니메이션이 멈춰 끌던 줄이 새 화면 위에 남고, 저장하거나 나가면 순서를 잃는다.
/// 그래서 다음 터치가 시작되거나 화면이 가려지면 애니메이션을 기다리지 않고 끝낸다.
class _PhraseCardState extends State<PhraseCard> {
  final _list = GlobalKey<SliverReorderableListState>();
  final _pointerRouter = GestureBinding.instance.pointerRouter;

  int _draggedIndex = 0;

  /// 놓았지만 아직 [PhraseCard.onReorder]로 알리지 않은 이동.
  ({int from, int to})? _dropped;
  bool _isWaitingForTouch = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (TickerMode.valuesOf(context).enabled) return;
    // 빌드하는 동안에는 목록을 바꿀 수 없다.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _finish();
    });
  }

  @override
  void didUpdateWidget(PhraseCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 개수가 바뀌면 목록이 순서 변경을 취소한다.
    if (widget.itemCount != oldWidget.itemCount) _dropped = null;
  }

  @override
  void dispose() {
    _stopWaiting();
    super.dispose();
  }

  void _stopWaiting() {
    if (_isWaitingForTouch) _pointerRouter.removeGlobalRoute(_onPointer);
    _isWaitingForTouch = false;
  }

  void _onPointer(PointerEvent event) {
    if (event is PointerDownEvent) _finish();
  }

  /// 놓은 줄은 바로 옮기고, 아직 끌고 있던 줄은 제자리로 돌린다.
  void _finish() {
    _stopWaiting();
    final dropped = _dropped;
    _dropped = null;
    _list.currentState?.cancelReorder();
    if (dropped != null) widget.onReorder(dropped.from, dropped.to);
  }

  void _onStart(int index) {
    _draggedIndex = index;
    widget.onReorderStart?.call();
  }

  /// insertIndex는 옮길 항목까지 센 위치다.
  void _onDrop(int insertIndex) {
    final from = _draggedIndex;
    final to = insertIndex > from ? insertIndex - 1 : insertIndex;
    if (to != from) _dropped = (from: from, to: to);
    _isWaitingForTouch = true;
    _pointerRouter.addGlobalRoute(_onPointer);
  }

  void _onReorder(int oldIndex, int newIndex) {
    _dropped = null;
    widget.onReorder(oldIndex, newIndex);
  }

  void _startDrag(
    int index,
    PointerDownEvent event,
    MultiDragGestureRecognizer recognizer,
  ) {
    final dropped = _dropped;
    _finish();
    _list.currentState?.startItemDragReorder(
      // 방금 끝낸 이동으로 밀려난 줄이면 새 위치로 바꾼다.
      index: switch (dropped) {
        (:final from, :final to) when from < index && index <= to => index - 1,
        (:final from, :final to) when to <= index && index < from => index + 1,
        _ => index,
      },
      event: event,
      recognizer: recognizer,
    );
    if (dropped == null) return;
    // 새 순서가 그려지기 전에는 새 위치가 다른 줄을 가리키므로 끌지 않는다.
    final start = recognizer.onStart;
    recognizer.onStart = (_) => null;
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => recognizer.onStart = start,
    );
  }

  @override
  Widget build(BuildContext context) => DecoratedSliver(
    decoration: const BoxDecoration(
      color: ReplyColors.white,
      borderRadius: ReplyRadius.r16,
    ),
    sliver: SliverMainAxisGroup(
      slivers: [
        SliverReorderableList(
          key: _list,
          itemCount: widget.itemCount,
          itemBuilder: widget.itemBuilder,
          onReorderStart: _onStart,
          onReorderEnd: _onDrop,
          onReorderItem: _onReorder,
          // 끄는 줄은 카드 밖에 그려지므로 그림자 없이 카드의 배경과 모서리만 입힌다.
          proxyDecorator: (child, _, _) => Material(
            color: ReplyColors.white,
            borderRadius: ReplyRadius.r16,
            clipBehavior: Clip.antiAlias,
            child: child,
          ),
        ),
        if (widget.footer case final footer?) SliverToBoxAdapter(child: footer),
      ],
    ),
  );
}

/// 카드 안의 한 줄. 마지막 줄이 아니면 아래에 구분선을 그린다.
class PhraseCardRow extends StatelessWidget {
  const PhraseCardRow({
    super.key,
    required this.showDivider,
    required this.child,
  });

  final bool showDivider;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      child,
      if (showDivider)
        const Divider(height: 1, thickness: 1, color: ReplyColors.gray100),
    ],
  );
}

/// 순서를 바꾸는 손잡이. [padding]까지 누를 수 있다.
class PhraseDragHandle extends StatelessWidget {
  const PhraseDragHandle({
    super.key,
    required this.index,
    required this.padding,
    this.enabled = true,
  });

  static const _extent = 24.0;

  final int index;
  final EdgeInsets padding;
  final bool enabled;

  // 위아래로 끌 때만 순서를 바꾼다. 옆으로 밀면 줄을 미는 동작에 양보한다.
  void _onPointerDown(BuildContext context, PointerDownEvent event) =>
      context.findAncestorStateOfType<_PhraseCardState>()?._startDrag(
        index,
        event,
        VerticalMultiDragGestureRecognizer(debugOwner: this)
          ..gestureSettings = MediaQuery.maybeGestureSettingsOf(context),
      );

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: enabled ? (event) => _onPointerDown(context, event) : null,
    child: ColoredBox(
      color: Colors.transparent,
      child: Padding(
        padding: padding,
        child: Image.asset(
          'assets/ui/drag.png',
          width: _extent,
          height: _extent,
          semanticLabel: '순서 바꾸기',
        ),
      ),
    ),
  );
}
