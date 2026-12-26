import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/reply_icon.dart';
import '../../core/reply_tokens.dart';
import '../view_models/feedback_view_model.dart';
import '../widgets/feedback_widgets.dart';
import 'customer_support_screen.dart';

class MyFeedbackScreen extends ConsumerWidget {
  const MyFeedbackScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => FeedbackPage(
    title: '내 문의',
    child: ref
        .watch(feedbackListProvider)
        .when(
          skipLoadingOnRefresh: false,
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, _) => FeedbackLoadError(
            retry: () => ref.invalidate(feedbackListProvider),
          ),
          data: (items) => items.isEmpty
              ? const Center(
                  child: Text('아직 보낸 문의가 없어요.', style: ReplyTextStyles.bodyM),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
                  itemCount: items.length,
                  separatorBuilder: (_, _) =>
                      const Divider(height: 1, color: ReplyColors.gray200),
                  itemBuilder: (context, index) {
                    final item = items[index];
                    return InkWell(
                      onTap: () => context.push(
                        '${CustomerSupportScreen.path}/inquiries/${item.id}',
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: ReplySpacing.s18,
                        ),
                        child: Row(
                          spacing: ReplySpacing.s12,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                spacing: ReplySpacing.s6,
                                children: [
                                  FeedbackMeta(item),
                                  Text(
                                    item.draft.summary,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: ReplyTextStyles.bodyMMedium.copyWith(
                                      color: ReplyColors.black,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const ReplyIcon(
                              ReplyGlyph.chevron,
                              size: 20,
                              color: ReplyColors.gray400,
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
  );
}
