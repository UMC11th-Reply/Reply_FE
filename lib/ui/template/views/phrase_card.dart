import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../core/reply_tokens.dart';

/// 카테고리와 문구를 묶어 보여 주는 흰 카드. 안쪽 목록은 손잡이로 순서를 바꾼다.
class PhraseCard extends StatelessWidget {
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
  final ValueChanged<int>? onReorderStart;

  /// 순서를 바꿀 수 없는 마지막 줄.
  final Widget? footer;

  @override
  Widget build(BuildContext context) => DecoratedSliver(
    decoration: const BoxDecoration(
      color: ReplyColors.white,
      borderRadius: ReplyRadius.r16,
    ),
    sliver: SliverMainAxisGroup(
      slivers: [
        SliverReorderableList(
          itemCount: itemCount,
          itemBuilder: itemBuilder,
          onReorderStart: onReorderStart,
          onReorderItem: onReorder,
          // 끄는 줄은 카드 밖에 그려지므로 그림자 없이 카드의 배경과 모서리만 입힌다.
          proxyDecorator: (child, _, _) => Material(
            color: ReplyColors.white,
            borderRadius: ReplyRadius.r16,
            clipBehavior: Clip.antiAlias,
            child: child,
          ),
        ),
        if (footer case final footer?) SliverToBoxAdapter(child: footer),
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

  @override
  Widget build(BuildContext context) => _VerticalDragStartListener(
    index: index,
    enabled: enabled,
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

/// 위아래로 끌 때만 순서를 바꾼다. 옆으로 밀면 줄을 미는 동작에 양보한다.
class _VerticalDragStartListener extends ReorderableDragStartListener {
  const _VerticalDragStartListener({
    required super.index,
    required super.enabled,
    required super.child,
  });

  @override
  MultiDragGestureRecognizer createRecognizer() =>
      VerticalMultiDragGestureRecognizer(debugOwner: this);
}
