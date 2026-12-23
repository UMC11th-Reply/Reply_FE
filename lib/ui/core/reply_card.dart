import 'package:flutter/material.dart';

import 'reply_tokens.dart';

class ReplyCard extends StatelessWidget {
  const ReplyCard({
    required this.child,
    this.color = ReplyColors.white,
    super.key,
  });

  final Widget child;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(color: color, borderRadius: ReplyRadius.r16),
      child: Padding(
        padding: const EdgeInsets.all(ReplySpacing.s16),
        child: child,
      ),
    );
  }
}
