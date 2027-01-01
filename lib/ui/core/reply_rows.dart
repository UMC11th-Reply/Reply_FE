import 'package:flutter/material.dart';

import 'reply_tokens.dart';

class ReplyHistoryRow extends StatelessWidget {
  const ReplyHistoryRow({
    super.key,
    required this.review,
    required this.reply,
    required this.time,
    required this.situationTag,
    this.urgent = false,
    this.showDivider = true,
    this.onTap,
  });

  final String review;
  final String reply;
  final String time;
  final Widget? situationTag;
  final bool urgent;
  final bool showDivider;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final urgentTag = urgent
        ? Container(
            padding: const EdgeInsets.symmetric(
              horizontal: ReplySpacing.s6,
              vertical: ReplySpacing.s2,
            ),
            decoration: const BoxDecoration(
              color: ReplyColors.errorLight,
              borderRadius: ReplyRadius.r6,
            ),
            child: Text(
              '긴급',
              style: ReplyTextStyles.captionBold.copyWith(
                color: ReplyColors.error,
              ),
            ),
          )
        : null;
    final preview = Text(
      review,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: ReplyTextStyles.bodyS.copyWith(color: ReplyColors.gray600),
    );
    final timestamp = Text(
      time,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: ReplyTextStyles.caption.copyWith(color: ReplyColors.gray400),
    );
    final content = Container(
      // 구분선은 레이아웃 높이에 포함하지 않는다.
      foregroundDecoration: showDivider
          ? const BoxDecoration(
              border: Border(bottom: BorderSide(color: ReplyColors.gray100)),
            )
          : null,
      padding: const EdgeInsets.symmetric(vertical: ReplySpacing.s16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        spacing: ReplySpacing.s6,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              if (_compact(context, constraints)) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: ReplySpacing.s6,
                  children: [
                    Wrap(
                      spacing: ReplySpacing.s8,
                      children: [?situationTag, ?urgentTag, timestamp],
                    ),
                    if (review.isNotEmpty) preview,
                  ],
                );
              }
              // 짧은 태그와 시각은 원래 너비로 두고, 길어져도 리뷰 공간은 남긴다.
              final metaConstraints = BoxConstraints(
                maxWidth: constraints.maxWidth * .3,
              );
              return Row(
                spacing: ReplySpacing.s8,
                children: [
                  if (situationTag case final tag?)
                    ConstrainedBox(
                      constraints: metaConstraints,
                      child: DefaultTextStyle.merge(
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        child: tag,
                      ),
                    ),
                  ?urgentTag,
                  Expanded(child: preview),
                  ConstrainedBox(
                    constraints: metaConstraints,
                    child: timestamp,
                  ),
                ],
              );
            },
          ),
          Text(
            reply,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: ReplyTextStyles.bodyMS.copyWith(color: ReplyColors.black),
          ),
        ],
      ),
    );
    if (onTap == null) return content;
    return Material(
      type: MaterialType.transparency,
      child: InkWell(onTap: onTap, child: content),
    );
  }
}

// 좁은 화면이나 글자 확대 시 후행 정보를 다음 줄로 배치한다.
bool _compact(BuildContext context, BoxConstraints constraints) =>
    constraints.maxWidth < MediaQuery.textScalerOf(context).scale(14) * 21;

class ReplyCountRow extends StatelessWidget {
  const ReplyCountRow({
    super.key,
    required this.label,
    required this.count,
    this.showDot = true,
    this.dotColor = ReplyColors.main500,
  });
  final String label;
  final String count;
  final bool showDot;
  final Color dotColor;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: ReplySpacing.s10),
    child: Row(
      spacing: ReplySpacing.s8,
      children: [
        if (showDot)
          DecoratedBox(
            decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
            child: const SizedBox.square(dimension: 8),
          ),
        Expanded(
          child: Text(
            label,
            style: ReplyTextStyles.bodyS.copyWith(color: ReplyColors.gray800),
          ),
        ),
        Text(
          count,
          style: ReplyTextStyles.bodySBold.copyWith(color: ReplyColors.black),
        ),
      ],
    ),
  );
}

enum ReplyRankChange {
  increased(ReplyColors.error),
  decreased(ReplyColors.success),
  unchanged(ReplyColors.gray400);

  const ReplyRankChange(this.color);
  final Color color;
}

class ReplyRankRow extends StatelessWidget {
  const ReplyRankRow({
    super.key,
    required this.rank,
    required this.title,
    required this.count,
    required this.change,
    required this.changeText,
    required this.action,
  });
  final int rank;
  final String title;
  final String count;
  final ReplyRankChange change;

  /// 비교할 지난달 자료가 없으면 null이며 증감 줄을 표시하지 않는다.
  final String? changeText;
  final Widget action;

  @override
  Widget build(BuildContext context) {
    final style = ReplyTextStyles.bodyMBold.copyWith(color: ReplyColors.black);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: ReplySpacing.s14),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = _compact(context, constraints);
          return Row(
            spacing: ReplySpacing.s12,
            children: [
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 20),
                child: Text(
                  '$rank',
                  textAlign: TextAlign.center,
                  style: ReplyTextStyles.bodyMLBold.copyWith(
                    color: ReplyColors.main500,
                  ),
                ),
              ),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: ReplySpacing.s2,
                  children: [
                    Wrap(
                      spacing: ReplySpacing.s6,
                      children: [
                        Text(title, style: style),
                        Text(count, style: style),
                      ],
                    ),
                    if (changeText case final text?)
                      Text(
                        text,
                        style: ReplyTextStyles.caption.copyWith(
                          color: change.color,
                        ),
                      ),
                    if (compact) action,
                  ],
                ),
              ),
              if (!compact) action,
            ],
          );
        },
      ),
    );
  }
}

class ReplyMenuReactionRow extends StatelessWidget {
  const ReplyMenuReactionRow({
    super.key,
    required this.menu,
    required this.good,
    required this.bad,
  });
  final String menu;
  final String good;
  final String bad;

  Widget _reaction(String label, String value, Color color) => Wrap(
    crossAxisAlignment: WrapCrossAlignment.center,
    spacing: ReplySpacing.s4,
    children: [
      Text(
        label,
        style: ReplyTextStyles.caption.copyWith(color: ReplyColors.gray400),
      ),
      Text(value, style: ReplyTextStyles.bodySBold.copyWith(color: color)),
    ],
  );

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: ReplySpacing.s12),
    child: LayoutBuilder(
      builder: (context, constraints) {
        final name = Text(
          menu,
          style: ReplyTextStyles.bodyMMedium.copyWith(color: ReplyColors.black),
        );
        final reactions = Wrap(
          spacing: ReplySpacing.s12,
          runSpacing: ReplySpacing.s6,
          children: [
            _reaction('좋아요', good, ReplyColors.main500),
            _reaction('아쉬워요', bad, ReplyColors.gray600),
          ],
        );
        if (_compact(context, constraints)) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            spacing: ReplySpacing.s6,
            children: [name, reactions],
          );
        }
        return Row(
          spacing: ReplySpacing.s12,
          children: [
            Expanded(child: name),
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: constraints.maxWidth * .6),
              child: reactions,
            ),
          ],
        );
      },
    ),
  );
}

class ReplyReviewQuote extends StatelessWidget {
  const ReplyReviewQuote({super.key, required this.review, required this.meta});
  final String review;
  final String meta;

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: ReplyColors.main50,
      borderRadius: ReplyRadius.r14,
      border: Border.all(color: ReplyColors.main100),
    ),
    padding: const EdgeInsets.symmetric(
      horizontal: ReplySpacing.s16,
      vertical: ReplySpacing.s14,
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: ReplySpacing.s6,
      children: [
        Text(
          review,
          style: ReplyTextStyles.bodyS.copyWith(color: ReplyColors.gray800),
        ),
        Text(
          meta,
          style: ReplyTextStyles.caption.copyWith(color: ReplyColors.gray400),
        ),
      ],
    ),
  );
}
