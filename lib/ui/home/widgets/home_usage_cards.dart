import 'package:flutter/material.dart';

import '../../core/reply_icon.dart';
import '../../core/reply_tokens.dart';

class HomeUsageCards extends StatelessWidget {
  const HomeUsageCards({
    super.key,
    required this.remaining,
    required this.refillDate,
    required this.onUsage,
  });
  final int remaining;
  final String refillDate;
  final VoidCallback onUsage;

  @override
  Widget build(BuildContext context) {
    final usage = Material(
      color: ReplyColors.main500,
      borderRadius: ReplyRadius.r18,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onUsage,
        child: Stack(
          children: [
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
            _Stat(label: '남은 AI 답글', value: '$remaining회', primary: true),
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
  const _Stat({required this.label, required this.value, this.primary = false});
  final String label;
  final String value;
  final bool primary;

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
                  color: primary ? ReplyColors.gray200 : ReplyColors.gray600,
                ),
              ),
            ),
            if (primary)
              const ReplyIcon(
                ReplyGlyph.chevron,
                size: 16,
                color: ReplyColors.white,
              ),
          ],
        ),
        Text(
          value,
          style: ReplyTextStyles.titleSBold.copyWith(
            color: primary ? ReplyColors.white : ReplyColors.black,
          ),
        ),
      ],
    ),
  );
}
