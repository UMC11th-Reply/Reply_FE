import 'package:flutter/material.dart';

import '../../../domain/models/reply_usage.dart';
import '../../core/reply_buttons.dart';
import '../../core/reply_tokens.dart';

/// 남은 횟수와 광고 버튼이 있는 카드 (2041:26896). 키캡 그림은 오른쪽에 맞춘다.
class UsageHeroCard extends StatelessWidget {
  const UsageHeroCard({
    super.key,
    required this.remaining,
    required this.onWatchAd,
  });

  final int remaining;
  final VoidCallback onWatchAd;

  @override
  Widget build(BuildContext context) {
    final color = remaining <= lowReplyCount
        ? ReplyColors.error
        : ReplyColors.main500;
    return ClipRRect(
      borderRadius: ReplyRadius.r18,
      child: ColoredBox(
        color: color,
        child: Stack(
          children: [
            Positioned(
              top: 3.52,
              right: -0.12,
              child: _Keycap(
                asset: 'assets/ui/keycap_small.png',
                extent: 85.64,
                opacity: 0.24,
                background: color,
                degrees: -14.81,
              ),
            ),
            Positioned(
              top: 43.14,
              right: -9.85,
              child: _Keycap(
                asset: 'assets/ui/keycap_large.png',
                extent: 154.89,
                opacity: 0.4,
                background: color,
                degrees: 8.82,
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(ReplySpacing.s20),
              child: SizedBox(
                width: double.infinity,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '이번 달 남은 AI 답글',
                      style: ReplyTextStyles.bodySMedium.copyWith(
                        color: ReplyColors.gray200,
                      ),
                    ),
                    const SizedBox(height: ReplySpacing.s2),
                    Text(
                      '$remaining회',
                      style: ReplyTextStyles.titleLBold.copyWith(
                        color: ReplyColors.white,
                      ),
                    ),
                    const SizedBox(height: ReplySpacing.s18),
                    ReplyButton.pill(
                      label: '광고 보고 $adRewardCount회 받기',
                      onPressed: onWatchAd,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Keycap extends StatelessWidget {
  const _Keycap({
    required this.asset,
    required this.extent,
    required this.opacity,
    required this.background,
    required this.degrees,
  });

  final String asset;
  final double extent;
  final double opacity;
  final Color background;
  final double degrees;

  @override
  Widget build(BuildContext context) => RotationTransition(
    turns: AlwaysStoppedAnimation(degrees / 360),
    child: Stack(
      children: [
        // 겹친 키캡이 비쳐 보이지 않게 배경색으로 먼저 가린다.
        Image.asset(
          asset,
          width: extent,
          height: extent,
          color: background,
          excludeFromSemantics: true,
        ),
        Image.asset(
          asset,
          width: extent,
          height: extent,
          opacity: AlwaysStoppedAnimation(opacity),
          excludeFromSemantics: true,
        ),
      ],
    ),
  );
}
