import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../domain/models/reply_usage.dart';
import '../../core/reply_buttons.dart';
import '../../core/reply_tokens.dart';
import '../../history/widgets/reply_history_widgets.dart';
import '../view_models/ad_reward_view_model.dart';
import '../view_models/usage_view_model.dart';

const _dimColor = Color(0x73000000);

/// 광고 팝업을 열고, 답글을 받으면 토스트로 알린다.
Future<void> openAdReward(BuildContext context) async {
  final rewarded = await showDialog<bool>(
    context: context,
    barrierColor: _dimColor,
    builder: (_) => const AdRewardDialog(),
  );
  if (rewarded != true || !context.mounted) return;
  showReplyToast(context, 'AI 답글 $adRewardCount회를 받았어요');
}

/// 광고 보기 팝업 (13:12750).
class AdRewardDialog extends ConsumerWidget {
  const AdRewardDialog({super.key});

  static const _width = 320.0;
  static const _captionGap = 11.0;

  Future<void> _watch(BuildContext context, WidgetRef ref) async {
    final rewarded = await ref
        .read(adRewardViewModelProvider.notifier)
        .watchAd();
    if (rewarded && context.mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(adRewardViewModelProvider);
    final remaining = ref.watch(usageViewModelProvider).value?.remainingCount;
    final isLoading = status == AdRewardStatus.loading;
    final error = switch (status) {
      AdRewardStatus.dismissed => '광고를 끝까지 보지 않아 답글을 받지 못했어요',
      AdRewardStatus.adFailed => '광고를 불러오지 못했어요\n잠시 후 다시 시도해 주세요',
      AdRewardStatus.rewardFailed => '답글을 받지 못했어요\n광고를 다시 보지 않아도 받을 수 있어요',
      _ => null,
    };
    return PopScope(
      canPop: !isLoading,
      child: Dialog(
        backgroundColor: ReplyColors.white,
        elevation: 0,
        insetPadding: const EdgeInsets.all(ReplySpacing.s16),
        constraints: const BoxConstraints(maxWidth: _width),
        shape: const RoundedRectangleBorder(borderRadius: ReplyRadius.r24),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            ReplySpacing.s24,
            ReplySpacing.s28,
            ReplySpacing.s24,
            ReplySpacing.s16,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '광고 보고 AI 답글 받기',
                textAlign: TextAlign.center,
                style: ReplyTextStyles.titleSBold.copyWith(
                  color: ReplyColors.black,
                ),
              ),
              const SizedBox(height: ReplySpacing.s8),
              Text(
                '광고를 끝까지 보면\nAI 답글 $adRewardCount회를 받을 수 있어요',
                textAlign: TextAlign.center,
                style: ReplyTextStyles.bodyM.copyWith(
                  color: ReplyColors.gray600,
                ),
              ),
              const SizedBox(height: ReplySpacing.s20),
              if (remaining != null) ...[
                _RemainingBox(remaining: remaining),
                const SizedBox(height: _captionGap),
              ],
              Semantics(
                liveRegion: error != null,
                child: Text(
                  error ?? '광고는 횟수 제한 없이 볼 수 있어요',
                  textAlign: TextAlign.center,
                  style: ReplyTextStyles.caption.copyWith(
                    color: error == null
                        ? ReplyColors.gray400
                        : ReplyColors.error,
                  ),
                ),
              ),
              const SizedBox(height: ReplySpacing.s20),
              ReplyButton.primary(
                label: switch (status) {
                  AdRewardStatus.loading => '광고 불러오는 중',
                  AdRewardStatus.rewardFailed => '답글 다시 받기',
                  _ => '광고 보기',
                },
                onPressed: isLoading ? null : () => _watch(context, ref),
              ),
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 44),
                child: ReplyButton.text(
                  label: '다음에 볼게요',
                  onPressed: isLoading ? null : () => Navigator.pop(context),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RemainingBox extends StatelessWidget {
  const _RemainingBox({required this.remaining});
  final int remaining;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '남은 AI 답글 $remaining회, 광고를 보면 ${remaining + adRewardCount}회',
    excludeSemantics: true,
    child: Container(
      padding: const EdgeInsets.symmetric(
        horizontal: ReplySpacing.s16,
        vertical: ReplySpacing.s14,
      ),
      decoration: const BoxDecoration(
        color: ReplyColors.main50,
        borderRadius: ReplyRadius.r14,
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            '남은 AI 답글',
            style: ReplyTextStyles.bodySMedium.copyWith(
              color: ReplyColors.gray600,
            ),
          ),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: ReplySpacing.s6,
            children: [
              Text(
                '$remaining회',
                style: ReplyTextStyles.bodyMMedium.copyWith(
                  color: ReplyColors.gray400,
                ),
              ),
              Text(
                '→',
                style: ReplyTextStyles.bodyMBold.copyWith(
                  color: ReplyColors.gray400,
                ),
              ),
              Text(
                '${remaining + adRewardCount}회',
                style: ReplyTextStyles.bodyMBold.copyWith(
                  color: ReplyColors.main500,
                ),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}
