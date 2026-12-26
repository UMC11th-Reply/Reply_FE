import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/reply_buttons.dart';
import '../core/reply_icon.dart';
import '../core/reply_navigation.dart';
import '../core/reply_tokens.dart';
import '../store/view_models/store_profile_view_model.dart';
import '../tone/view_models/tone_view_model.dart';

enum MyDestination {
  storeProfile,
  menu,
  rewards,
  blockedWords,
  tone,
  templates,
  report,
  history,
  logout,
  withdrawal,
}

class MyScreen extends ConsumerWidget {
  const MyScreen({
    super.key,
    required this.onSettings,
    this.destinations = const {},
    this.storeName,
    this.toneSummary,
    this.templateSummary = '4개 카테고리',
    this.reportSummary = '최근 3개월',
    this.historySummary = '38건',
  });

  final VoidCallback onSettings;
  final Map<MyDestination, VoidCallback> destinations;
  final String? storeName;
  final String? toneSummary;
  final String templateSummary;
  final String reportSummary;
  final String historySummary;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final storeName =
        this.storeName ?? ref.watch(storeNameProvider).value ?? '';
    return Column(
      children: [
        ReplyAppBar.title(title: '마이', onSettings: onSettings),
        Expanded(
          child: ListView(
            padding: EdgeInsets.only(
              bottom: ReplySpacing.s16 + MediaQuery.paddingOf(context).bottom,
            ),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  ReplySpacing.s20,
                  ReplySpacing.s24,
                  ReplySpacing.s20,
                  ReplySpacing.s24,
                ),
                child: Column(
                  spacing: ReplySpacing.s10,
                  children: [
                    Image.asset(
                      'assets/ui/my_profile_avatar.png',
                      width: 72,
                      height: 72,
                      excludeFromSemantics: true,
                    ),
                    Text(
                      storeName,
                      textAlign: TextAlign.center,
                      style: ReplyTextStyles.bodyMLBold,
                    ),
                    ReplyButton.pill(
                      type: ReplyPillType.gray,
                      disabledLabelColor: ReplyColors.black,
                      label: '가게 프로필 수정',
                      onPressed: destinations[MyDestination.storeProfile],
                    ),
                    const SizedBox(height: ReplySpacing.s8),
                    Material(
                      color: ReplyColors.main500,
                      borderRadius: ReplyRadius.r18,
                      clipBehavior: Clip.antiAlias,
                      child: Padding(
                        padding: const EdgeInsets.only(
                          top: ReplySpacing.s16,
                          bottom: 19,
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            _MyShortcut(
                              label: '메뉴 및 서비스 등록',
                              asset: 'assets/ui/my_menu.png',
                              iconSize: 40,
                              iconGap: ReplySpacing.s6,
                              onTap: destinations[MyDestination.menu],
                            ),
                            const _ShortcutDivider(),
                            _MyShortcut(
                              label: '보상 정책',
                              asset: 'assets/ui/my_rewards.png',
                              iconSize: 34,
                              iconGap: 9,
                              onTap: destinations[MyDestination.rewards],
                            ),
                            const _ShortcutDivider(),
                            _MyShortcut(
                              label: '금지어 설정',
                              asset: 'assets/ui/my_blocked_words.png',
                              iconSize: 36,
                              iconGap: 9,
                              onTap: destinations[MyDestination.blockedWords],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(
                height: 12,
                thickness: 12,
                color: ReplyColors.gray100,
              ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: ReplySpacing.s20,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const _SectionLabel('답글'),
                    _MyRow(
                      title: '생성 말투 관리',
                      detail:
                          toneSummary ??
                          ref.watch(
                            toneViewModelProvider.select(
                              (state) => state.selected.title,
                            ),
                          ),
                      onTap: destinations[MyDestination.tone],
                    ),
                    _MyRow(
                      title: '기본 문구 관리',
                      detail: templateSummary,
                      onTap: destinations[MyDestination.templates],
                    ),
                    const Divider(height: 24, color: ReplyColors.gray100),
                    const _SectionLabel('기록'),
                    _MyRow(
                      title: '월별 리포트',
                      detail: reportSummary,
                      onTap: destinations[MyDestination.report],
                    ),
                    _MyRow(
                      title: '답글 내역',
                      detail: historySummary,
                      onTap: destinations[MyDestination.history],
                    ),
                    Center(
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: _AccountLink(
                              label: '로그아웃',
                              color: ReplyColors.gray600,
                              onPressed: destinations[MyDestination.logout],
                            ),
                          ),
                          const SizedBox(
                            height: 12,
                            child: VerticalDivider(
                              width: 1,
                              thickness: 1,
                              color: ReplyColors.gray200,
                            ),
                          ),
                          Flexible(
                            child: _AccountLink(
                              label: '회원 탈퇴',
                              color: ReplyColors.gray400,
                              onPressed: destinations[MyDestination.withdrawal],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _AccountLink extends StatelessWidget {
  const _AccountLink({
    required this.label,
    required this.color,
    required this.onPressed,
  });

  final String label;
  final Color color;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: onPressed,
    style: TextButton.styleFrom(
      foregroundColor: color,
      disabledForegroundColor: ReplyColors.gray400,
      textStyle: ReplyTextStyles.bodySMedium,
      minimumSize: const Size(0, 44),
      padding: const EdgeInsets.symmetric(horizontal: ReplySpacing.s14),
    ),
    child: Text(label, textAlign: TextAlign.center),
  );
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.label);

  final String label;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(
      top: ReplySpacing.s12,
      bottom: ReplySpacing.s4,
    ),
    child: Text(
      label,
      style: ReplyTextStyles.caption.copyWith(color: ReplyColors.gray600),
    ),
  );
}

class _MyShortcut extends StatelessWidget {
  const _MyShortcut({
    required this.label,
    required this.asset,
    required this.iconSize,
    required this.iconGap,
    required this.onTap,
  });

  final String label;
  final String asset;
  final double iconSize;
  final double iconGap;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Expanded(
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: ReplySpacing.s6),
        child: Column(
          spacing: iconGap,
          children: [
            Image.asset(
              asset,
              width: iconSize,
              height: iconSize,
              excludeFromSemantics: true,
            ),
            Text(
              label,
              textAlign: TextAlign.center,
              style: ReplyTextStyles.bodySMedium.copyWith(
                color: ReplyColors.white,
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _ShortcutDivider extends StatelessWidget {
  const _ShortcutDivider();

  @override
  Widget build(BuildContext context) => const SizedBox(
    width: 1,
    height: 56,
    child: ColoredBox(color: Color(0x4DFFFFFF)),
  );
}

class _MyRow extends StatelessWidget {
  const _MyRow({
    required this.title,
    required this.detail,
    required this.onTap,
  });

  final String title;
  final String detail;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    title: Text(title, style: ReplyTextStyles.bodyMBold),
    trailing: Row(
      mainAxisSize: MainAxisSize.min,
      spacing: ReplySpacing.s8,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 104),
          child: Text(
            detail,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.end,
            style: ReplyTextStyles.bodyS.copyWith(color: ReplyColors.gray600),
          ),
        ),
        const ReplyIcon(
          ReplyGlyph.chevron,
          size: 20,
          color: ReplyColors.gray400,
        ),
      ],
    ),
    onTap: onTap,
  );
}
