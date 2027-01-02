import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../domain/models/store_notice.dart';
import '../../core/reply_buttons.dart';
import '../../core/reply_navigation.dart';
import '../../core/reply_tokens.dart';
import '../../history/widgets/reply_history_widgets.dart';
import '../../store/view_models/notice_board_view_model.dart';
import '../../store/views/notice_empty_card.dart';
import '../../store/views/notice_scaffold.dart';
import '../../store/views/notice_tag.dart';
import '../home_view_model.dart';

class HomeNoticeSection extends ConsumerWidget {
  const HomeNoticeSection({
    super.key,
    required this.notices,
    required this.onEdit,
    required this.onAdd,
  });

  /// 불러오는 중이거나 실패하면 null이다.
  final List<HomeNotice>? notices;
  final VoidCallback onEdit;
  final VoidCallback onAdd;

  Future<void> _enable(BuildContext context, WidgetRef ref) async {
    final done = await ref
        .read(noticeBoardViewModelProvider.notifier)
        .setEnabled(true);
    if (done == false && context.mounted) {
      showReplyToast(context, '바꾸지 못했어요. 잠시 후 다시 시도해 주세요');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notices = this.notices;
    final board = ref.watch(noticeBoardViewModelProvider).value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ReplySectionTitle(
          title: '답글에 함께 들어가는 공지',
          action: ReplyButton.link(label: '전체보기', onPressed: onEdit),
        ),
        const SizedBox(height: 1),
        if (notices == null)
          const _NoticeUnavailable()
        else if (notices.isEmpty)
          NoticeEmptyCard(
            title: '아직 등록한 공지가 없어요',
            description: '휴무나 이벤트처럼 답글에 함께 넣을 내용을 적어 두세요',
            actionLabel: '+ 공지 추가하기',
            onAction: onAdd,
          )
        else if (board != null && !board.isEnabled)
          NoticeEmptyCard(
            title: '지금은 답글에 공지를 넣지 않고 있어요',
            description: "'답글에 공지 넣기'를 켜면 새로 만드는\nAI 답글 끝에 공지 내용이 함께 들어가요",
            showArrow: true,
            actionLabel: '답글에 공지 넣기 켜기',
            onAction: () => _enable(context, ref),
          )
        else
          _NoticeCard(
            rows: [for (final notice in notices) _NoticeRow(notice: notice)],
          ),
      ],
    );
  }
}

class _NoticeCard extends StatelessWidget {
  const _NoticeCard({required this.rows});
  final List<Widget> rows;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: ReplyColors.white,
      borderRadius: ReplyRadius.r16,
      border: Border.all(color: ReplyColors.gray100, width: 1.5),
    ),
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
    child: Column(
      children: [
        for (final (index, row) in rows.indexed)
          DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: BoxDecoration(
              border: index == rows.length - 1
                  ? null
                  : const Border(
                      bottom: BorderSide(color: ReplyColors.gray100),
                    ),
            ),
            child: row,
          ),
      ],
    ),
  );
}

class _NoticeRow extends StatelessWidget {
  const _NoticeRow({required this.notice});
  final HomeNotice notice;

  bool get isEnded => notice.status == NoticeStatus.ended;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 14),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 10,
      children: [
        if (notice.pinned)
          Semantics(
            label: '고정',
            child: const CustomPaint(
              size: Size(20, 22),
              painter: _PinPainter(),
            ),
          )
        else
          const SizedBox(
            width: 20,
            height: 14,
            child: Align(
              alignment: Alignment.bottomCenter,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: ReplyColors.main500,
                  shape: BoxShape.circle,
                ),
                child: SizedBox.square(dimension: 5),
              ),
            ),
          ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 2,
            children: [
              Text(
                notice.text,
                style: ReplyTextStyles.bodyMMedium.copyWith(
                  color: isEnded ? ReplyColors.gray400 : ReplyColors.black,
                ),
              ),
              Wrap(
                spacing: ReplySpacing.s6,
                runSpacing: ReplySpacing.s4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  NoticeTag.status(notice.status),
                  if (notice.everyReply) NoticeTag.everyReply(),
                  if (notice.period case final period?)
                    Text(
                      period,
                      style: ReplyTextStyles.caption.copyWith(
                        color: isEnded
                            ? ReplyColors.gray400
                            : ReplyColors.gray600,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _NoticeUnavailable extends ConsumerWidget {
  const _NoticeUnavailable();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final board = ref.watch(noticeBoardViewModelProvider);
    if (board.isLoading || !board.hasError) return const NoticeLoading();
    return NoticeMessage(
      message: '공지를 불러오지 못했어요',
      onAction: () => ref.invalidate(noticeBoardViewModelProvider),
    );
  }
}

// Figma Icon/Pin의 24×24 벡터를 20×20 공지 아이콘에 맞춘다.
class _PinPainter extends CustomPainter {
  const _PinPainter();
  @override
  void paint(Canvas canvas, Size size) {
    canvas.translate(0, 2);
    canvas.scale(size.width / 24);
    final paint = Paint()
      ..color = ReplyColors.gray400
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.8;
    final pin = Path()
      ..moveTo(9, 3)
      ..lineTo(15, 3)
      ..lineTo(14, 8)
      ..lineTo(17, 11)
      ..lineTo(17, 13)
      ..lineTo(7, 13)
      ..lineTo(7, 11)
      ..lineTo(10, 8)
      ..close();
    canvas.drawPath(pin, paint);
    canvas.drawPath(pin, paint..style = PaintingStyle.stroke);
    canvas.drawLine(const Offset(12, 13), const Offset(12, 20), paint);
  }

  @override
  bool shouldRepaint(_PinPainter oldDelegate) => false;
}
