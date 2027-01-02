import 'dart:math';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../domain/models/reply_record.dart';
import '../../core/reply_buttons.dart';
import '../../core/reply_feedback.dart';
import '../../core/reply_rows.dart';
import '../../core/reply_tokens.dart';

String dayLabel(DateTime date) => '${date.month}월 ${date.day}일';
String timeLabel(DateTime date) {
  final hour = date.hour % 12;
  return '${date.hour < 12 ? '오전' : '오후'} ${hour == 0 ? 12 : hour}:${date.minute.toString().padLeft(2, '0')}';
}

String recentTime(DateTime date, DateTime now) {
  final elapsed = now.difference(date);
  if (DateUtils.isSameDay(date, now)) {
    if (elapsed.inMinutes < 1) return '방금 전';
    if (elapsed.inHours < 1) return '${elapsed.inMinutes}분 전';
    return '${elapsed.inHours}시간 전';
  }
  if (DateUtils.isSameDay(date, DateTime(now.year, now.month, now.day - 1))) {
    return '어제';
  }
  return dayLabel(date);
}

class SituationTag extends StatelessWidget {
  const SituationTag(ReviewSituation this.situation, {super.key});
  const SituationTag.urgent({super.key}) : situation = null;

  /// null이면 긴급 표시다.
  final ReviewSituation? situation;

  @override
  Widget build(BuildContext context) {
    final (background, color) = switch (situation) {
      ReviewSituation.praise => (ReplyColors.main50, ReplyColors.main500),
      ReviewSituation.request => (ReplyColors.gray100, ReplyColors.gray800),
      _ => (ReplyColors.errorLight, ReplyColors.error),
    };
    return Container(
      decoration: BoxDecoration(
        color: background,
        borderRadius: ReplyRadius.r6,
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: ReplySpacing.s6,
        vertical: ReplySpacing.s2,
      ),
      child: Text(
        situation?.label ?? '긴급',
        style: ReplyTextStyles.captionBold.copyWith(color: color),
      ),
    );
  }
}

class RecordRow extends StatelessWidget {
  const RecordRow(
    this.record, {
    super.key,
    required this.time,
    required this.divider,
  });
  final ReplyRecord record;
  final String time;
  final bool divider;

  @override
  Widget build(BuildContext context) => ReplyHistoryRow(
    review: record.review ?? '',
    reply: record.reply,
    time: time,
    urgent: record.urgent,
    showDivider: divider,
    situationTag: switch (record.situation) {
      final situation? => SituationTag(situation),
      null => null,
    },
    onTap: () {
      if (ModalRoute.isCurrentOf(context) == true) {
        context.push('/replies/${Uri.encodeComponent(record.id)}');
      }
    },
  );
}

class HistoryEmpty extends StatelessWidget {
  const HistoryEmpty({super.key, this.onGuide, this.query});
  final VoidCallback? onGuide;
  final ReplyQuery? query;

  @override
  Widget build(BuildContext context) {
    final filtered = query != null && !query!.isUnrestricted;
    final word = query?.keyword ?? '';
    return Container(
      decoration: filtered
          ? null
          : BoxDecoration(
              color: ReplyColors.white,
              borderRadius: ReplyRadius.r16,
              border: Border.all(color: ReplyColors.gray100),
            ),
      padding: EdgeInsets.fromLTRB(20, filtered ? 80 : 28, 20, 24),
      child: Column(
        spacing: ReplySpacing.s6,
        children: [
          Text(
            filtered
                ? (word.isEmpty ? '검색 결과가 없어요' : "'$word' 검색 결과가 없어요")
                : '아직 만든 답글이 없어요',
            textAlign: TextAlign.center,
            style: ReplyTextStyles.bodyMBold.copyWith(color: ReplyColors.black),
          ),
          Text(
            filtered
                ? '다른 단어로 찾거나 필터를 바꿔 보세요'
                : '리뷰 앱에서 Reply 키보드로 답글을 만들면\n여기에 최근 답글이 보여요',
            textAlign: TextAlign.center,
            style: ReplyTextStyles.bodyS.copyWith(color: ReplyColors.gray600),
          ),
          if (onGuide != null)
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: ReplyButton.pill(
                label: '키보드 사용법 보기',
                type: ReplyPillType.gray,
                onPressed: onGuide,
              ),
            ),
        ],
      ),
    );
  }
}

class ReplyLoadError extends StatelessWidget {
  const ReplyLoadError({
    super.key,
    required this.onRetry,
    this.missing = false,
  });
  final VoidCallback onRetry;
  final bool missing;
  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        missing ? '답글 기록을 찾을 수 없어요.' : '답글을 불러오지 못했어요.',
        style: ReplyTextStyles.bodyM,
      ),
      ReplyButton.text(label: '다시 시도', onPressed: onRetry),
    ],
  );
}

/// 토스트가 하단 버튼 영역에서 28만큼 떨어지는 여백 (886:15783).
const _toastButtonInset = 78.0;

/// 피그마의 홈 표시줄 높이. 홈 버튼이 있는 기기는 이만큼을 여백으로 더한다.
const _homeIndicator = 34.0;

/// 화면 아래에 고정한 버튼이 있으면 aboveButton을 켜서 버튼을 가리지 않게 한다.
/// 피그마의 위치가 다른 화면은 홈 표시줄 위로 띄울 여백을 bottomInset으로 정한다.
ScaffoldFeatureController<SnackBar, SnackBarClosedReason> showReplyToast(
  BuildContext context,
  String message, {
  bool aboveButton = false,
  double? bottomInset,
  VoidCallback? onPressed,
}) {
  final messenger = ScaffoldMessenger.of(context);
  final safeBottom = MediaQuery.viewPaddingOf(context).bottom;
  final inset = bottomInset ?? (aboveButton ? _toastButtonInset : null);
  messenger.hideCurrentSnackBar();
  return messenger.showSnackBar(
    SnackBar(
      backgroundColor: Colors.transparent,
      elevation: 0,
      duration: const Duration(seconds: 2),
      // 화면 낭독기를 쓰면 누르는 토스트가 저절로 사라지지 않게 한다.
      persist: onPressed != null && MediaQuery.accessibleNavigationOf(context),
      behavior: inset == null ? null : SnackBarBehavior.floating,
      margin: inset == null
          ? null
          : EdgeInsets.only(
              bottom: inset + max(0, _homeIndicator - safeBottom),
            ),
      content: Center(
        heightFactor: 1,
        child: ReplyToast(message: message, onPressed: onPressed),
      ),
    ),
  );
}

Future<bool> confirmDeletion(
  BuildContext context, {
  String title = '이 답글 기록을 삭제할까요?',
  String description = '삭제하면 되돌릴 수 없고\n월별 리포트 집계에서도 빠져요.',
}) async {
  FocusScope.of(context).unfocus();
  final result = await showDialog<bool>(
    context: context,
    barrierColor: const Color(0x73000000),
    useSafeArea: false,
    builder: (dialogContext) {
      void finish(bool confirmed) {
        if (ModalRoute.isCurrentOf(dialogContext) == true) {
          Navigator.pop(dialogContext, confirmed);
        }
      }

      final padding = MediaQuery.paddingOf(dialogContext);
      final inset = padding.top > padding.bottom ? padding.top : padding.bottom;
      return SafeArea(
        minimum: EdgeInsets.symmetric(vertical: inset),
        child: ReplyDialog(
          title: title,
          description: description,
          confirmLabel: '삭제하기',
          cancelLabel: '취소',
          onConfirm: () => finish(true),
          onCancel: () => finish(false),
        ),
      );
    },
  );
  return result == true;
}
