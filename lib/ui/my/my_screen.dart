import 'package:flutter/material.dart';

import '../core/reply_buttons.dart';
import '../core/reply_icon.dart';
import '../core/reply_navigation.dart';
import '../core/reply_tokens.dart';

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

class MyScreen extends StatelessWidget {
  const MyScreen({
    super.key,
    required this.onSettings,
    this.destinations = const {},
    this.storeName = '리플리 카페',
    this.toneSummary = '친근함',
    this.templateSummary = '4개 카테고리',
    this.reportSummary = '최근 3개월',
    this.historySummary = '38건',
  });

  final VoidCallback onSettings;
  final Map<MyDestination, VoidCallback> destinations;
  final String storeName;
  final String toneSummary;
  final String templateSummary;
  final String reportSummary;
  final String historySummary;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        ReplyAppBar.title(title: '마이', onSettings: onSettings),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.only(bottom: ReplySpacing.s16),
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
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        color: ReplyColors.white,
                        shape: BoxShape.circle,
                      ),
                      child: Padding(
                        padding: EdgeInsets.all(ReplySpacing.s16),
                        child: Image(
                          image: AssetImage('assets/ui/logo.png'),
                          width: 36,
                          height: 36,
                          excludeFromSemantics: true,
                        ),
                      ),
                    ),
                    Text(
                      storeName,
                      textAlign: TextAlign.center,
                      style: ReplyTextStyles.bodyMLBold,
                    ),
                    ReplyButton.pill(
                      type: ReplyPillType.gray,
                      label: '가게 프로필 수정',
                      onPressed: destinations[MyDestination.storeProfile],
                    ),
                    const SizedBox(height: ReplySpacing.s8),
                    Material(
                      color: ReplyColors.main500,
                      borderRadius: ReplyRadius.r20,
                      clipBehavior: Clip.antiAlias,
                      child: Row(
                        children: [
                          _MyShortcut(
                            label: '메뉴 등록',
                            icon: Icons.menu_book_outlined,
                            onTap: destinations[MyDestination.menu],
                          ),
                          _MyShortcut(
                            label: '보상 정책',
                            icon: Icons.workspace_premium_outlined,
                            onTap: destinations[MyDestination.rewards],
                          ),
                          _MyShortcut(
                            label: '금지어 설정',
                            icon: Icons.sms_outlined,
                            onTap: destinations[MyDestination.blockedWords],
                          ),
                        ],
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
                      detail: toneSummary,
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
                      child: Wrap(
                        alignment: WrapAlignment.center,
                        children: [
                          ReplyButton.text(
                            label: '로그아웃',
                            onPressed: destinations[MyDestination.logout],
                          ),
                          ReplyButton.text(
                            label: '회원 탈퇴',
                            onPressed: destinations[MyDestination.withdrawal],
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
    required this.icon,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Expanded(
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          vertical: ReplySpacing.s20,
          horizontal: ReplySpacing.s6,
        ),
        child: Column(
          spacing: ReplySpacing.s8,
          children: [
            Icon(icon, color: ReplyColors.white, size: 24),
            Text(
              label,
              textAlign: TextAlign.center,
              style: ReplyTextStyles.caption.copyWith(color: ReplyColors.white),
            ),
          ],
        ),
      ),
    ),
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
      spacing: ReplySpacing.s4,
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 104),
          child: Text(
            detail,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.end,
            style: ReplyTextStyles.caption.copyWith(color: ReplyColors.gray600),
          ),
        ),
        const ReplyIcon(
          ReplyGlyph.chevron,
          size: 16,
          color: ReplyColors.gray600,
        ),
      ],
    ),
    onTap: onTap,
  );
}
