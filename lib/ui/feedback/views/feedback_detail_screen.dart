import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/reply_tokens.dart';
import '../view_models/feedback_view_model.dart';
import '../widgets/feedback_widgets.dart';

class FeedbackDetailScreen extends ConsumerWidget {
  const FeedbackDetailScreen({super.key, required this.feedbackId});
  final String feedbackId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = feedbackDetailProvider(feedbackId);
    final bodyStyle = ReplyTextStyles.bodyM.copyWith(
      color: ReplyColors.gray800,
    );
    return FeedbackPage(
      title: '문의 상세',
      child: ref
          .watch(provider)
          .when(
            skipLoadingOnRefresh: false,
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, _) =>
                FeedbackLoadError(retry: () => ref.invalidate(provider)),
            data: (entry) {
              final draft = entry.draft;
              return ListView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 40),
                children: [
                  Column(
                    spacing: ReplySpacing.s20,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      FeedbackMeta(entry, detail: true),
                      if (draft.title.trim().isNotEmpty)
                        Text(
                          draft.title.trim(),
                          style: ReplyTextStyles.bodyMLBold.copyWith(
                            color: ReplyColors.black,
                          ),
                        ),
                      if (draft.reason case final reason?)
                        Text(reason.label, style: ReplyTextStyles.bodyMBold),
                      if (draft.body.trim().isNotEmpty)
                        Text(draft.body.trim(), style: bodyStyle),
                      if (draft.reproduction case final value?)
                        Text(
                          '같은 행동을 하면 항상 나타나는 오류인가요?\n${value.label}',
                          style: bodyStyle,
                        ),
                      if (entry.environment case final env?)
                        Text(
                          '앱 버전 ${env.version} · ${env.device}',
                          style: ReplyTextStyles.bodyS,
                        ),
                      if (entry.imageUrls.isNotEmpty)
                        Wrap(
                          spacing: ReplySpacing.s8,
                          runSpacing: ReplySpacing.s8,
                          children: [
                            for (final url in entry.imageUrls)
                              ClipRRect(
                                borderRadius: ReplyRadius.r12,
                                child: Image.network(
                                  url,
                                  width: 72,
                                  height: 72,
                                  fit: BoxFit.cover,
                                  semanticLabel: '첨부한 스크린샷',
                                  errorBuilder: (_, _, _) => _BrokenPhoto(
                                    // 사진 주소가 만료됐을 수 있어 문의를 다시 받는다.
                                    retry: () => ref.invalidate(provider),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      if (entry.answer case final answer?) ...[
                        const Divider(height: 1, color: ReplyColors.gray200),
                        Container(
                          decoration: const BoxDecoration(
                            color: ReplyColors.white,
                            borderRadius: ReplyRadius.r14,
                          ),
                          padding: const EdgeInsets.all(ReplySpacing.s16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            spacing: ReplySpacing.s8,
                            children: [
                              Wrap(
                                spacing: ReplySpacing.s6,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(
                                    'Reply 팀 답변',
                                    style: ReplyTextStyles.bodySBold.copyWith(
                                      color: ReplyColors.main500,
                                    ),
                                  ),
                                  Text(
                                    feedbackDate(answer.date),
                                    style: ReplyTextStyles.caption.copyWith(
                                      color: ReplyColors.gray400,
                                    ),
                                  ),
                                ],
                              ),
                              Text(answer.text, style: bodyStyle),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              );
            },
          ),
    );
  }
}

/// 불러오지 못한 사진 자리. 누르면 다시 불러온다.
class _BrokenPhoto extends StatelessWidget {
  const _BrokenPhoto({required this.retry});
  final VoidCallback retry;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    child: GestureDetector(
      onTap: retry,
      child: Container(
        width: 72,
        height: 72,
        color: ReplyColors.gray200,
        alignment: Alignment.center,
        child: Text(
          '다시\n시도',
          semanticsLabel: '사진 다시 불러오기',
          textAlign: TextAlign.center,
          style: ReplyTextStyles.captionBold.copyWith(
            color: ReplyColors.gray800,
          ),
        ),
      ),
    ),
  );
}
