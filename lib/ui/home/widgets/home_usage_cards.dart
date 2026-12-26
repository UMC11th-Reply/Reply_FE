import 'package:flutter/material.dart';

import '../../../domain/models/reply_usage.dart';
import '../../core/reply_icon.dart';
import '../../core/reply_tokens.dart';

class HomeUsageCards extends StatelessWidget {
  const HomeUsageCards({
    super.key,
    required this.remaining,
    required this.refillDate,
    required this.onUsage,
  });

  /// 불러오는 중이거나 실패하면 null이다.
  final int? remaining;
  final String refillDate;
  final VoidCallback onUsage;

  @override
  Widget build(BuildContext context) {
    final remaining = this.remaining;
    final isLow = remaining != null && remaining <= lowReplyCount;
    final usage = Material(
      color: isLow ? ReplyColors.errorLight : ReplyColors.main500,
      borderRadius: ReplyRadius.r18,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onUsage,
        child: Stack(
          children: [
            if (!isLow)
              Positioned(
                right: 0,
                top: 0,
                child: Image.asset(
                  'assets/ui/usage_keys.png',
                  width: 92,
                  height: 97,
                  excludeFromSemantics: true,
                ),
              ),
            _Stat(
              label: '남은 AI 답글',
              value: remaining == null ? '—' : '$remaining회',
              primary: true,
              isLow: isLow,
            ),
          ],
        ),
      ),
    );
    final refill = DecoratedBox(
      decoration: BoxDecoration(
        color: ReplyColors.white,
        borderRadius: ReplyRadius.r18,
        border: Border.all(color: ReplyColors.gray100),
      ),
      child: _Stat(label: '다음 충전일', value: refillDate),
    );
    return LayoutBuilder(
      builder: (context, box) {
        if (box.maxWidth < MediaQuery.textScalerOf(context).scale(14) * 19) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 10,
            children: [usage, refill],
          );
        }
        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 10,
            children: [
              Expanded(flex: 169, child: usage),
              Expanded(flex: 171, child: refill),
            ],
          ),
        );
      },
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({
    required this.label,
    required this.value,
    this.primary = false,
    this.isLow = false,
  });
  final String label;
  final String value;
  final bool primary;
  final bool isLow;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: 97),
    padding: const EdgeInsets.fromLTRB(18, 16, 14, 18),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 6,
      children: [
        Row(
          spacing: 2,
          children: [
            Flexible(
              child: Text(
                label,
                style: ReplyTextStyles.bodySMedium.copyWith(
                  color: isLow
                      ? ReplyColors.error
                      : primary
                      ? ReplyColors.gray200
                      : ReplyColors.gray600,
                ),
              ),
            ),
            if (primary)
              ReplyIcon(
                ReplyGlyph.chevron,
                size: 16,
                color: isLow ? ReplyColors.error : ReplyColors.white,
              ),
          ],
        ),
        Text(
          value,
          style: ReplyTextStyles.titleSBold.copyWith(
            color: isLow
                ? ReplyColors.error
                : primary
                ? ReplyColors.white
                : ReplyColors.black,
          ),
        ),
      ],
    ),
  );
}
