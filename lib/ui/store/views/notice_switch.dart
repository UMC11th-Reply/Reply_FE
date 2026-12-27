import 'package:flutter/material.dart';

import '../../core/reply_tokens.dart';

/// 스위치 (13:14852). onChanged가 null이면 비활성화한다.
///
/// 그림 크기는 48×28이다. 누르는 영역이 더 필요하면 줄 전체를 누를 수 있게 한다.
class NoticeSwitch extends StatelessWidget {
  const NoticeSwitch({super.key, required this.value, required this.onChanged});

  static const _size = Size(48, 28);
  static const _knobExtent = 24.0;
  static const _knobShadow = BoxShadow(
    color: Color(0x26000000),
    offset: Offset(0, 1),
    blurRadius: 3,
  );

  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final onChanged = this.onChanged;
    return Semantics(
      toggled: value,
      enabled: onChanged != null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onChanged == null ? null : () => onChanged(!value),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          width: _size.width,
          height: _size.height,
          padding: const EdgeInsets.all(ReplySpacing.s2),
          alignment: value ? Alignment.centerRight : Alignment.centerLeft,
          decoration: BoxDecoration(
            borderRadius: ReplyRadius.r14,
            color: switch ((onChanged, value)) {
              (null, _) => ReplyColors.gray100,
              (_, true) => ReplyColors.main500,
              (_, false) => ReplyColors.gray200,
            },
          ),
          child: const DecoratedBox(
            decoration: BoxDecoration(
              color: ReplyColors.white,
              shape: BoxShape.circle,
              boxShadow: [_knobShadow],
            ),
            child: SizedBox.square(dimension: _knobExtent),
          ),
        ),
      ),
    );
  }
}
