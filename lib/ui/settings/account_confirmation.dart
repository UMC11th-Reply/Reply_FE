import 'package:flutter/material.dart';

import '../core/reply_feedback.dart';

enum AccountAction { logout, withdrawal }

Future<void> showAccountConfirmation(
  BuildContext context,
  AccountAction action, {
  VoidCallback? onConfirmed,
}) {
  final (title, description, confirmLabel) = switch (action) {
    AccountAction.logout => ('로그아웃할까요?', '로그아웃하면 키보드는 기본 문구만 쓸 수 있어요.', '로그아웃'),
    AccountAction.withdrawal => (
      '정말 탈퇴할까요?',
      '탈퇴하면 답글 기록과 말투 학습 데이터가 바로 삭제되고 되돌릴 수 없어요.',
      '탈퇴하기',
    ),
  };

  return showDialog<void>(
    context: context,
    builder: (dialogContext) => ReplyDialog(
      title: title,
      description: onConfirmed == null
          ? '$description\n\n계정 연동 후 사용할 수 있어요.'
          : description,
      confirmLabel: confirmLabel,
      cancelLabel: '취소',
      destructive: action == AccountAction.withdrawal,
      onConfirm: onConfirmed == null
          ? null
          : () {
              Navigator.of(dialogContext).pop();
              onConfirmed();
            },
      onCancel: () => Navigator.of(dialogContext).pop(),
    ),
  );
}
