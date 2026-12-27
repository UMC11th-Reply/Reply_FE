import 'package:flutter/material.dart';

import '../../core/reply_feedback.dart';

/// 공지를 지우기 전에 확인한다. [삭제]를 누르면 true를 돌려준다.
Future<bool> confirmNoticeDeletion(BuildContext context) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => ReplyDialog(
      title: '이 공지를 삭제할까요?',
      description: '삭제하면 되돌릴 수 없어요',
      confirmLabel: '삭제',
      cancelLabel: '취소',
      destructive: true,
      onConfirm: () => Navigator.pop(context, true),
      onCancel: () => Navigator.pop(context, false),
    ),
  );
  return confirmed ?? false;
}
