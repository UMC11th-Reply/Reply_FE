import 'package:flutter/material.dart';

import 'reply_icon.dart';
import 'reply_tokens.dart';

class ReplyTopBar extends StatelessWidget {
  const ReplyTopBar({
    super.key,
    required this.title,
    required this.onBack,
    this.trailing,
  });
  final String title;
  final VoidCallback onBack;

  /// 오른쪽 버튼. 제목이 가운데에 오도록 뒤로가기와 같은 너비(44)로 만든다.
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: 56),
    padding: const EdgeInsets.symmetric(horizontal: ReplySpacing.s10),
    child: Row(
      children: [
        ReplyBarButton(ReplyGlyph.back, '뒤로가기', onBack),
        Expanded(
          child: Text(
            title,
            textAlign: TextAlign.center,
            style: ReplyTextStyles.bodyMLBold.copyWith(
              color: ReplyColors.black,
            ),
          ),
        ),
        trailing ?? const SizedBox(width: 44),
      ],
    ),
  );
}

class ReplyBarButton extends StatelessWidget {
  const ReplyBarButton(
    this.icon,
    this.label,
    this.onPressed, {
    super.key,
    this.filled = false,
  });
  final ReplyGlyph icon;
  final String label;
  final VoidCallback onPressed;
  final bool filled;

  @override
  Widget build(BuildContext context) => IconButton(
    onPressed: onPressed,
    tooltip: label,
    iconSize: icon.size,
    style: IconButton.styleFrom(
      padding: EdgeInsets.zero,
      fixedSize: const Size.square(40),
      tapTargetSize: MaterialTapTargetSize.padded,
      visualDensity: VisualDensity.comfortable,
      backgroundColor: filled ? ReplyColors.white : Colors.transparent,
    ),
    icon: ReplyIcon(icon),
  );
}

/// SafeArea와 화면 이동은 호출자가 담당한다.
class ReplyAppBar extends StatelessWidget {
  const ReplyAppBar.home({
    super.key,
    required VoidCallback this.onTicket,
    required VoidCallback this.onNotification,
    this.notificationBadge,
  }) : title = null,
       onSettings = null;
  const ReplyAppBar.title({
    super.key,
    required String this.title,
    required VoidCallback this.onSettings,
  }) : onTicket = null,
       onNotification = null,
       notificationBadge = null;

  final String? title;
  final VoidCallback? onTicket;
  final VoidCallback? onNotification;
  final VoidCallback? onSettings;
  final Widget? notificationBadge;

  @override
  Widget build(BuildContext context) {
    if (title != null) {
      return Container(
        constraints: const BoxConstraints(minHeight: 56),
        padding: const EdgeInsets.fromLTRB(
          ReplySpacing.s20,
          ReplySpacing.s8,
          ReplySpacing.s10,
          ReplySpacing.s4,
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                title!,
                style: ReplyTextStyles.bodyLBold.copyWith(
                  color: ReplyColors.black,
                ),
              ),
            ),
            ReplyBarButton(ReplyGlyph.settings, '설정', onSettings!),
          ],
        ),
      );
    }
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 51),
      child: Row(
        spacing: ReplySpacing.s4,
        children: [
          Image.asset(
            'assets/ui/logo.png',
            width: 45.12,
            height: 43.75,
            semanticLabel: 'Reply',
          ),
          const Spacer(),
          ReplyBarButton(ReplyGlyph.ticket, '크레딧', onTicket!, filled: true),
          Stack(
            clipBehavior: Clip.none,
            children: [
              ReplyBarButton(
                ReplyGlyph.bell,
                '알림',
                onNotification!,
                filled: true,
              ),
              if (notificationBadge != null)
                Positioned(
                  top: ReplySpacing.s2,
                  right: ReplySpacing.s2,
                  child: IgnorePointer(child: notificationBadge!),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class ReplySectionTitle extends StatelessWidget {
  const ReplySectionTitle({super.key, required this.title, this.action});
  final String title;
  final Widget? action;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => Row(
      spacing: ReplySpacing.s8,
      children: [
        Expanded(
          child: Text(
            title,
            style: ReplyTextStyles.bodyLBold.copyWith(color: ReplyColors.black),
          ),
        ),
        if (action != null)
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: constraints.maxWidth * .5),
            child: action,
          ),
      ],
    ),
  );
}

enum ReplyTab { home, my }

class ReplyBottomNavigation extends StatelessWidget {
  const ReplyBottomNavigation({
    super.key,
    required this.selectedTab,
    required this.onTabSelected,
  });
  final ReplyTab selectedTab;
  final ValueChanged<ReplyTab> onTabSelected;

  @override
  Widget build(BuildContext context) => Center(
    widthFactor: 1,
    heightFactor: 1,
    child: Container(
      width: 210,
      padding: const EdgeInsets.symmetric(
        horizontal: ReplySpacing.s6,
        vertical: 5,
      ),
      decoration: const BoxDecoration(
        color: ReplyColors.white,
        borderRadius: ReplyRadius.r100,
        boxShadow: ReplyShadows.bottomNavigation,
      ),
      child: Row(
        children: [
          for (final tab in ReplyTab.values) Expanded(child: _tab(tab)),
        ],
      ),
    ),
  );

  Widget _tab(ReplyTab tab) {
    final selected = selectedTab == tab;
    final asset = tab == ReplyTab.home ? 'home' : 'profile';
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? ReplyColors.navigationSelected : Colors.transparent,
        borderRadius: ReplyRadius.r100,
        child: InkWell(
          onTap: () => onTabSelected(tab),
          borderRadius: ReplyRadius.r100,
          child: Container(
            constraints: const BoxConstraints(minHeight: 64),
            padding: const EdgeInsets.symmetric(vertical: 7),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              spacing: 5,
              children: [
                Image.asset(
                  'assets/ui/$asset${selected ? '_selected' : ''}.png',
                  width: 24,
                  height: 24,
                  excludeFromSemantics: true,
                ),
                Text(
                  tab == ReplyTab.home ? '홈' : '마이',
                  style:
                      (selected
                              ? ReplyTextStyles.bodySBold
                              : ReplyTextStyles.bodyS)
                          .copyWith(color: ReplyColors.navigationForeground),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
