import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/reply_buttons.dart';
import '../core/reply_menu.dart';
import '../core/reply_navigation.dart';
import '../core/reply_tokens.dart';
import '../store/view_models/store_profile_view_model.dart';
import '../store/views/store_profile_photo.dart';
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
    final profile = ref.watch(savedStoreProfileProvider).value;
    final storeName = this.storeName ?? profile?.name ?? '';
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
                  ReplySpacing.s16,
                  ReplySpacing.s20,
                  ReplySpacing.s24,
                ),
                child: Column(
                  spacing: ReplySpacing.s12,
                  children: [
                    // 아래 버튼과 같은 동작이라 음성 안내에서는 뺀다.
                    GestureDetector(
                      excludeFromSemantics: true,
                      onTap: destinations[MyDestination.storeProfile],
                      child: StoreProfilePhoto(
                        size: 72,
                        category: profile?.category,
                        photo: profile?.photo,
                      ),
                    ),
                    Text(
                      storeName,
                      textAlign: TextAlign.center,
                      style: ReplyTextStyles.bodyLBold.copyWith(
                        color: ReplyColors.black,
                      ),
                    ),
                    ReplyButton.pill(
                      type: ReplyPillType.gray,
                      disabledLabelColor: ReplyColors.black,
                      label: '가게 프로필 수정',
                      onPressed: destinations[MyDestination.storeProfile],
                    ),
                    const SizedBox.shrink(), // 간격 12를 한 번 더 둔다.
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
                              label: '메뉴 및 서비스',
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
                height: 13,
                thickness: 13,
                color: ReplyColors.gray100,
              ),
              ReplyMenuSection(
                title: '답글',
                divider: true,
                children: [
                  ReplyMenuRow(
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
                  ReplyMenuRow(
                    title: '기본 문구 관리',
                    detail: templateSummary,
                    onTap: destinations[MyDestination.templates],
                  ),
                ],
              ),
              ReplyMenuSection(
                title: '기록',
                children: [
                  ReplyMenuRow(
                    title: '월별 리포트',
                    detail: reportSummary,
                    onTap: destinations[MyDestination.report],
                  ),
                  ReplyMenuRow(
                    title: '답글 내역',
                    detail: historySummary,
                    onTap: destinations[MyDestination.history],
                  ),
                ],
              ),
              const SizedBox(height: ReplySpacing.s6),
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
