import 'package:flutter/material.dart';

import 'reply_theme.dart';

class ReplyCard extends StatelessWidget {
  const ReplyCard({required this.child, this.color = Colors.white, super.key});

  final Widget child;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(replyCardRadius),
      ),
      child: Padding(padding: const EdgeInsets.all(16), child: child),
    );
  }
}
