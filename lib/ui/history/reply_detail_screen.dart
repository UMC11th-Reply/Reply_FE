import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/reply_repository.dart';
import '../../domain/models/reply_record.dart';
import '../core/reply_buttons.dart';
import '../core/reply_navigation.dart';
import '../core/reply_tokens.dart';
import 'reply_history_view_model.dart';
import 'widgets/reply_history_widgets.dart';

class ReplyDetailScreen extends ConsumerStatefulWidget {
  const ReplyDetailScreen({super.key, required this.replyId});
  final String replyId;

  @override
  ConsumerState<ReplyDetailScreen> createState() => _DetailState();
}

class _DetailState extends ConsumerState<ReplyDetailScreen> {
  bool confirming = false;
  bool copying = false;
  bool closing = false;

  Future<void> copy(String text) async {
    if (copying) return;
    copying = true;
    try {
      await Clipboard.setData(ClipboardData(text: text));
      if (mounted) showReplyToast(context, '답글을 복사했어요.');
    } catch (_) {
      if (mounted) showReplyToast(context, '복사하지 못했어요.');
    } finally {
      copying = false;
    }
  }

  Future<void> delete() async {
    if (confirming) return;
    confirming = true;
    try {
      if (!await confirmDeletion(context) || !mounted) return;
      final deleted = await ref
          .read(replyDeletionProvider.notifier)
          .deleteOne(widget.replyId);
      if (deleted && mounted && ModalRoute.isCurrentOf(context) == true) {
        closing = true;
        Navigator.pop(context);
      }
    } catch (_) {
      if (mounted) showReplyToast(context, '삭제하지 못했어요. 다시 시도해 주세요.');
    } finally {
      confirming = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = replyDetailProvider(widget.replyId);
    final record = ref.watch(provider);
    final busy = ref.watch(replyDeletionProvider);
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            ReplyTopBar(
              title: '답글 상세',
              onBack: () => Navigator.maybePop(context),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
                child: record.when(
                  // 삭제한 화면이 닫히는 동안 오류 문구가 보이지 않게 한다.
                  skipError: closing,
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (error, _) => ReplyLoadError(
                    missing: error is ReplyNotFound,
                    onRetry: () => ref.invalidate(provider),
                  ),
                  data: (value) => content(value, busy),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget content(ReplyRecord record, bool busy) {
    final date = record.createdAt.toLocal();
    final muted = ReplyTextStyles.caption.copyWith(color: ReplyColors.gray400);
    final label = ReplyTextStyles.bodySBold.copyWith(
      color: ReplyColors.gray600,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 16,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 6,
            runSpacing: 6,
            children: [
              Wrap(
                spacing: 6,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (record.situation case final situation?)
                    SituationTag(situation),
                  if (record.urgent) const SituationTag.urgent(),
                  if (record.causes.isNotEmpty)
                    Text(
                      record.causes.map((cause) => cause.label).join(', '),
                      style: ReplyTextStyles.bodySMedium.copyWith(
                        color: ReplyColors.gray600,
                      ),
                    ),
                ],
              ),
              Text('${dayLabel(date)} ${timeLabel(date)}', style: muted),
            ],
          ),
        ),
        if (record.review case final review?)
          _Panel(
            children: [
              Row(
                children: [
                  Expanded(child: Text('고객님 리뷰', style: label)),
                  if (record.rating != null)
                    Text('별점 ${record.rating}점', style: muted),
                ],
              ),
              Text(
                review,
                style: ReplyTextStyles.bodyM.copyWith(color: ReplyColors.black),
              ),
            ],
          ),
        _Panel(
          children: [
            Text('보낸 답글', style: label),
            Text(
              record.reply,
              style: ReplyTextStyles.bodyM.copyWith(color: ReplyColors.black),
            ),
            ReplyButton.pill(
              label: '답글 복사',
              type: ReplyPillType.gray,
              onPressed: () => copy(record.reply),
            ),
          ],
        ),
        Center(
          child: ReplyButton.text(
            label: '이 기록 삭제하기',
            onPressed: busy ? null : delete,
          ),
        ),
      ],
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
    decoration: const BoxDecoration(
      color: ReplyColors.white,
      borderRadius: ReplyRadius.r18,
    ),
    padding: const EdgeInsets.all(20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 10,
      children: children,
    ),
  );
}
