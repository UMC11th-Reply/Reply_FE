import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../domain/models/reply_usage.dart';
import '../../core/reply_buttons.dart';
import '../../core/reply_navigation.dart';
import '../../core/reply_tokens.dart';
import '../view_models/usage_view_model.dart';
import 'ad_reward_dialog.dart';
import 'usage_calendar.dart';
import 'usage_hero_card.dart';

/// 남은 AI 답글 상세 화면.
class UsageScreen extends ConsumerWidget {
  const UsageScreen({super.key});

  void _leave(BuildContext context) {
    if (Navigator.canPop(context)) {
      Navigator.pop(context);
    } else {
      GoRouter.maybeOf(context)?.go('/');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    backgroundColor: ReplyColors.background,
    body: SafeArea(
      bottom: false,
      child: Column(
        children: [
          ReplyTopBar(title: '남은 AI 답글', onBack: () => _leave(context)),
          Expanded(
            child: switch (ref.watch(usageViewModelProvider)) {
              AsyncValue(:final value?) => _UsageBody(usage: value),
              AsyncError(isLoading: false) => _LoadFailure(
                onRetry: () => ref.invalidate(usageViewModelProvider),
              ),
              _ => const Center(
                child: CircularProgressIndicator(
                  color: ReplyColors.main500,
                  semanticsLabel: '불러오는 중',
                ),
              ),
            },
          ),
        ],
      ),
    ),
  );
}

class _LoadFailure extends StatelessWidget {
  const _LoadFailure({required this.onRetry});
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(ReplySpacing.s20),
      child: Column(
        spacing: ReplySpacing.s16,
        children: [
          Text(
            '남은 AI 답글을 불러오지 못했어요',
            textAlign: TextAlign.center,
            style: ReplyTextStyles.bodyM.copyWith(color: ReplyColors.gray600),
          ),
          ReplyButton.pill(
            label: '다시 시도',
            type: ReplyPillType.dark,
            onPressed: onRetry,
          ),
        ],
      ),
    ),
  );
}

class _UsageBody extends StatelessWidget {
  const _UsageBody({required this.usage});

  static const _inset = EdgeInsets.symmetric(horizontal: ReplySpacing.s20);
  static const _sectionGap = 32.0;
  static const _bottomGap = 40.0;
  static const _bandHeight = 13.0;

  final ReplyUsage usage;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.only(top: ReplySpacing.s12, bottom: _bottomGap),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: _inset,
          child: _Headline(month: usage.today.month, used: usage.usedCount),
        ),
        const SizedBox(height: ReplySpacing.s24),
        Padding(
          padding: _inset,
          child: UsageHeroCard(
            remaining: usage.remainingCount,
            onWatchAd: () => openAdReward(context),
          ),
        ),
        const SizedBox(height: ReplySpacing.s12),
        Padding(
          padding: _inset,
          child: _Breakdown(usage: usage),
        ),
        const SizedBox(height: _sectionGap),
        const ColoredBox(
          color: ReplyColors.gray100,
          child: SizedBox(height: _bandHeight),
        ),
        const SizedBox(height: _sectionGap),
        Padding(
          padding: _inset,
          child: UsageCalendar(
            usage: usage,
            onShowReplies: () => context.push('/replies'),
          ),
        ),
        const SizedBox(height: ReplySpacing.s16),
        Padding(
          padding: _inset,
          child: Text(
            'AI 답글은 매월 1일 0시에 ${usage.baseCount}회로 다시 채워져요.\n'
            '광고로 받은 답글도 이때 함께 초기화돼요.',
            textAlign: TextAlign.center,
            style: ReplyTextStyles.caption.copyWith(color: ReplyColors.gray400),
          ),
        ),
      ],
    ),
  );
}

class _Headline extends StatelessWidget {
  const _Headline({required this.month, required this.used});
  final int month;
  final int used;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: ReplySpacing.s6,
    children: [
      Text(
        used == 0
            ? '$month월에는 아직\nReply로 쓴 답글이 없어요'
            : '$month월에 Reply로\n답글 $used개를 썼어요',
        style: ReplyTextStyles.titleSBold.copyWith(color: ReplyColors.black),
      ),
      Text(
        used == 0 ? '첫 답글을 만들어 보세요!' : '꾸준히 답글을 챙기고 계시네요!',
        style: ReplyTextStyles.bodyM.copyWith(color: ReplyColors.gray600),
      ),
    ],
  );
}

class _Breakdown extends StatelessWidget {
  const _Breakdown({required this.usage});
  final ReplyUsage usage;

  @override
  Widget build(BuildContext context) {
    const divider = Divider(
      height: 1,
      thickness: 1,
      color: ReplyColors.gray100,
    );
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: ReplySpacing.s20,
        vertical: ReplySpacing.s6,
      ),
      decoration: const BoxDecoration(
        color: ReplyColors.white,
        borderRadius: ReplyRadius.r18,
      ),
      child: Column(
        children: [
          _BreakdownRow(
            label: '기본으로 받은 답글',
            value: '${usage.baseCount}회',
            color: ReplyColors.black,
          ),
          divider,
          _BreakdownRow(
            label: '광고로 받은 답글',
            value: '+${usage.adCount}회',
            color: ReplyColors.main500,
          ),
          divider,
          _BreakdownRow(
            label: '사용한 답글',
            value: '-${usage.usedCount}회',
            color: ReplyColors.gray600,
          ),
        ],
      ),
    );
  }
}

class _BreakdownRow extends StatelessWidget {
  const _BreakdownRow({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: ReplySpacing.s12),
      child: Row(
        spacing: ReplySpacing.s8,
        children: [
          Expanded(
            child: Text(
              label,
              style: ReplyTextStyles.bodyS.copyWith(color: ReplyColors.gray600),
            ),
          ),
          Text(value, style: ReplyTextStyles.bodyMBold.copyWith(color: color)),
        ],
      ),
    ),
  );
}
