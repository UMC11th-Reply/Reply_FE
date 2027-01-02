import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../domain/models/feedback.dart';
import '../../core/reply_menu.dart';
import '../../core/reply_tokens.dart';
import '../../history/widgets/reply_history_widgets.dart';
import '../view_models/feedback_view_model.dart';
import '../widgets/feedback_widgets.dart';

class CustomerSupportScreen extends ConsumerWidget {
  const CustomerSupportScreen({super.key});
  static const path = '/my/settings/support';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final count = ref.watch(feedbackListProvider).value?.length;
    return FeedbackPage(
      title: '고객센터',
      child: ListView(
        padding: const EdgeInsets.only(top: ReplySpacing.s20, bottom: 48),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: ReplySpacing.s20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: ReplySpacing.s4,
              children: [
                Text(
                  '어떤 의견을 보내려 하시나요?',
                  style: ReplyTextStyles.bodyMLBold.copyWith(
                    color: ReplyColors.black,
                  ),
                ),
                Text(
                  '보낸 의견은 Reply 팀에 바로 전달돼요.',
                  style: ReplyTextStyles.bodyS.copyWith(
                    color: ReplyColors.gray600,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: ReplySpacing.s20),
          for (final type in FeedbackType.values)
            ReplyMenuRow(
              title: type.label,
              onTap: () async {
                final sent = await context.push<bool>('$path/new/${type.name}');
                if (sent == true && context.mounted) {
                  showReplyToast(context, '의견을 보냈어요');
                }
              },
            ),
          const SizedBox(height: ReplySpacing.s8),
          const ColoredBox(
            color: ReplyColors.gray100,
            child: SizedBox(height: 13),
          ),
          const SizedBox(height: ReplySpacing.s8),
          ReplyMenuRow(
            title: '내 문의',
            detail: count == null ? null : '$count건',
            onTap: () => context.push('$path/inquiries'),
          ),
        ],
      ),
    );
  }
}
