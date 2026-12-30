import 'package:flutter/widgets.dart';

import 'reply_tokens.dart';

/// 공통 원본의 프레임 안쪽 여백까지 포함한 3배율 자산.
enum ReplyGlyph {
  back(24),
  close(16),
  chevron(24),
  search(20),
  ticket(30),
  bell(30),
  settings(22),
  plus(24);

  const ReplyGlyph(this.size);
  final double size;
}

class ReplyIcon extends StatelessWidget {
  const ReplyIcon(
    this.glyph, {
    super.key,
    this.size,
    this.color,
    this.semanticLabel,
  });
  final ReplyGlyph glyph;
  final double? size;
  final Color? color;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final extent = size ?? glyph.size;
    return Image.asset(
      'assets/ui/${glyph.name}.png',
      width: extent,
      height: extent,
      color:
          color ?? (glyph == ReplyGlyph.chevron ? ReplyColors.gray900 : null),
      semanticLabel: semanticLabel,
      excludeFromSemantics: semanticLabel == null,
    );
  }
}
