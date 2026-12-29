import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/clock.dart';
import '../../../domain/models/store_notice.dart';
import '../../core/reply_buttons.dart';
import '../../core/reply_navigation.dart';
import '../../core/reply_tokens.dart';
import '../../history/widgets/reply_history_widgets.dart';
import '../../store/view_models/notice_board_view_model.dart';
import '../../store/views/notice_empty_card.dart';
import '../../store/views/notice_labels.dart';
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

  static const _maxRows = 3;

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
    final board = ref.watch(noticeBoardViewModelProvider).value;
    final hasRegistered = board?.notices.isNotEmpty ?? false;
    final today = ref.watch(todayProvider);
    final hasScheduled =
        board?.notices.any(
          (notice) => notice.statusOn(today) == NoticeStatus.scheduled,
        ) ??
        false;
    final ended =
        board
            ?.orderedOn(today)
            .where((notice) => notice.statusOn(today) == NoticeStatus.ended)
            .take(_maxRows)
            .toList() ??
        const <StoreNotice>[];
    final notices = this.notices ?? const <HomeNotice>[];
    final visible = [
      ...notices.where((n) => n.pinned),
      ...notices.where((n) => !n.pinned),
    ].take(_maxRows).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ReplySectionTitle(
          title: '답글에 함께 들어가는 공지',
          action: ReplyButton.link(label: '전체보기', onPressed: onEdit),
        ),
        const SizedBox(height: 1),
        if (this.notices == null)
          const _NoticeUnavailable()
        else if (hasRegistered && !board!.isEnabled)
          NoticeEmptyCard(
            title: '지금은 답글에 공지를 넣지 않고 있어요',
            description: "'답글에 공지 넣기'를 켜면 새로 만드는\nAI 답글 끝에 공지 내용이 함께 들어가요",
            showArrow: true,
            actionLabel: '답글에 공지 넣기 켜기',
            onAction: () => _enable(context, ref),
          )
        else if (visible.isEmpty && hasScheduled)
          NoticeEmptyCard(
            title: '지금 답글에 들어가는 공지가 없어요',
            description: '예정된 공지는 시작하는 날부터 들어가요',
            actionLabel: '+ 공지 추가하기',
            onAction: onAdd,
          )
        else if (visible.isEmpty && ended.isNotEmpty)
          // 끝난 공지만 남으면 흐리게 보여 준다 (13:12871).
          _NoticeCard(
            rows: [
              for (final notice in ended)
                _NoticeRow(
                  text: notice.content,
                  period: noticePeriod(notice, today),
                  isEnded: true,
                ),
            ],
          )
        else if (visible.isEmpty)
          NoticeEmptyCard(
            title: '아직 등록한 공지가 없어요',
            description: '휴무나 이벤트처럼 답글에 함께 넣을 내용을 적어 두세요',
            actionLabel: '+ 공지 추가하기',
            onAction: onAdd,
          )
        else
          _NoticeCard(
            rows: [
              for (final notice in visible)
                _NoticeRow(
                  text: notice.text,
                  period: notice.pinned ? null : notice.period,
                  pinned: notice.pinned,
                ),
            ],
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
  const _NoticeRow({
    required this.text,
    required this.period,
    this.pinned = false,
    this.isEnded = false,
  });

  final String text;
  final String? period;
  final bool pinned;
  final bool isEnded;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 14),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 10,
      children: [
        if (pinned)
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
                text,
                style: ReplyTextStyles.bodyMMedium.copyWith(
                  color: isEnded ? ReplyColors.gray400 : ReplyColors.black,
                ),
              ),
              if (isEnded || period != null)
                Wrap(
                  spacing: ReplySpacing.s6,
                  runSpacing: ReplySpacing.s4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (isEnded) NoticeTag.status(NoticeStatus.ended),
                    if (period case final period?)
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
