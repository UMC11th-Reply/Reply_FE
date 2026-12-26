import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../domain/models/feedback.dart';
import '../../core/reply_buttons.dart';
import '../../core/reply_feedback.dart';
import '../../core/reply_navigation.dart';
import '../../core/reply_tokens.dart';

class FeedbackPage extends StatelessWidget {
  const FeedbackPage({
    super.key,
    required this.title,
    required this.child,
    this.footer,
    this.busy = false,
  });
  final String title;
  final Widget child;
  final Widget? footer;
  final bool busy;

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !busy,
    child: Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            ReplyTopBar(
              title: title,
              onBack: () {
                if (!busy) context.pop();
              },
            ),
            Expanded(child: child),
            ?footer,
          ],
        ),
      ),
    ),
  );
}

void showFeedbackToast(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..removeCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        elevation: 0,
        backgroundColor: Colors.transparent,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 2),
        content: Center(heightFactor: 1, child: ReplyToast(message: message)),
      ),
    );
}

String feedbackDate(DateTime date, {bool time = false}) {
  final local = date.toLocal();
  final day = '${local.month}월 ${local.day}일';
  if (!time) return day;
  final hour = local.hour % 12;
  return '$day ${local.hour < 12 ? "오전" : "오후"} ${hour == 0 ? 12 : hour}:${local.minute.toString().padLeft(2, "0")}';
}

class FeedbackMeta extends StatelessWidget {
  const FeedbackMeta(this.entry, {this.detail = false, super.key});
  final FeedbackEntry entry;
  final bool detail;

  @override
  Widget build(BuildContext context) {
    final color = switch (entry.status) {
      FeedbackStatus.received => ReplyColors.gray600,
      FeedbackStatus.answered => ReplyColors.main500,
      FeedbackStatus.applied => ReplyColors.success,
    };
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: ReplySpacing.s6,
      runSpacing: ReplySpacing.s4,
      children: [
        Container(
          decoration: BoxDecoration(
            color: entry.status == FeedbackStatus.answered
                ? ReplyColors.main100
                : ReplyColors.gray100,
            borderRadius: BorderRadius.circular(8),
          ),
          padding: const EdgeInsets.symmetric(
            horizontal: ReplySpacing.s8,
            vertical: 3,
          ),
          child: Text(
            entry.status.label,
            style: ReplyTextStyles.captionBold.copyWith(color: color),
          ),
        ),
        Text(
          entry.draft.type.shortLabel,
          style: ReplyTextStyles.captionBold.copyWith(
            color: ReplyColors.gray800,
          ),
        ),
        Text(
          feedbackDate(entry.createdAt, time: detail),
          style: ReplyTextStyles.caption.copyWith(color: ReplyColors.gray400),
        ),
      ],
    );
  }
}

class FeedbackLoadError extends StatelessWidget {
  const FeedbackLoadError({super.key, required this.retry});
  final VoidCallback retry;

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(ReplySpacing.s20),
      child: Column(
        children: [
          const Text('문의를 불러오지 못했어요.', style: ReplyTextStyles.bodyM),
          ReplyButton.text(label: '다시 시도', onPressed: retry),
        ],
      ),
    ),
  );
}
