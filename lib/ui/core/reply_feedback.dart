import 'package:flutter/material.dart';

import 'reply_buttons.dart';
import 'reply_tokens.dart';

/// 표시 및 닫기 정책은 다이얼로그를 여는 화면에서 결정한다.
class ReplyDialog extends StatelessWidget {
  const ReplyDialog({
    super.key,
    required this.title,
    required this.description,
    required this.confirmLabel,
    required this.cancelLabel,
    required this.onConfirm,
    required this.onCancel,
    this.destructive = false,
  });
  final String title;
  final String description;
  final String confirmLabel;
  final String cancelLabel;
  final VoidCallback? onConfirm;
  final VoidCallback onCancel;
  final bool destructive;

  @override
  Widget build(BuildContext context) => Dialog(
    backgroundColor: ReplyColors.white,
    elevation: 0,
    insetPadding: const EdgeInsets.all(ReplySpacing.s16),
    constraints: const BoxConstraints(maxWidth: 320),
    shape: const RoundedRectangleBorder(borderRadius: ReplyRadius.r24),
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        ReplySpacing.s24,
        ReplySpacing.s28,
        ReplySpacing.s24,
        ReplySpacing.s16,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            title,
            textAlign: TextAlign.center,
            style: ReplyTextStyles.titleSBold.copyWith(
              color: ReplyColors.black,
            ),
          ),
          const SizedBox(height: ReplySpacing.s8),
          Text(
            description,
            textAlign: TextAlign.center,
            style: ReplyTextStyles.bodyM.copyWith(color: ReplyColors.gray600),
          ),
          const SizedBox(height: ReplySpacing.s24),
          ReplyButton.primary(
            label: confirmLabel,
            onPressed: onConfirm,
            destructive: destructive,
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: ReplyButton.text(label: cancelLabel, onPressed: onCancel),
          ),
        ],
      ),
    ),
  );
}

class ReplyToast extends StatelessWidget {
  const ReplyToast({super.key, required this.message, this.onPressed});
  final String message;

  /// 있으면 밑줄을 긋고 눌러서 실행하는 토스트가 된다 (1585:17739).
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    button: onPressed == null ? null : true,
    child: GestureDetector(
      onTap: onPressed,
      child: Opacity(
        opacity: 0.92,
        child: Container(
          decoration: const BoxDecoration(
            color: ReplyColors.black,
            borderRadius: ReplyRadius.r12,
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: ReplySpacing.s18,
            vertical: ReplySpacing.s8,
          ),
          child: Text(
            message,
            textAlign: TextAlign.center,
            style: ReplyTextStyles.bodySMedium.copyWith(
              color: ReplyColors.white,
              decoration: onPressed == null ? null : TextDecoration.underline,
              decorationColor: ReplyColors.white,
            ),
          ),
        ),
      ),
    ),
  );
}
