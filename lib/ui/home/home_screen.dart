import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/models/monthly_report.dart';
import '../core/reply_icon.dart';
import '../core/reply_navigation.dart';
import '../core/reply_tokens.dart';
import '../history/widgets/reply_history_widgets.dart';
import '../report/view_models/report_view_model.dart';
import 'home_view_model.dart';
import 'keyboard_banner.dart';
import 'widgets/home_notice_section.dart';
import 'widgets/home_usage_cards.dart';
import 'widgets/notification_sheet.dart';
import 'widgets/recent_replies_section.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({
    super.key,
    this.onTicket,
    this.onNotification,
    this.onUsage,
    this.onReport,
    this.onNoticeEdit,
    this.onNoticeAdd,
    this.onKeyboardSetup,
    this.onKeyboardGuide,
    this.notificationBadge,
  });
  final VoidCallback? onTicket;
  final VoidCallback? onNotification;
  final VoidCallback? onUsage;
  final ValueChanged<YearMonth>? onReport;
  final VoidCallback? onNoticeEdit;
  final VoidCallback? onNoticeAdd;

  /// 키보드 꺼짐 배너에서 여는 키보드 설정 안내.
  final VoidCallback? onKeyboardSetup;

  /// 답글이 없을 때 '키보드 사용법 보기'가 여는 화면. 아직 정해지지 않았다.
  final VoidCallback? onKeyboardGuide;
  final Widget? notificationBadge;

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final _usageKey = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final home = ref.watch(homeSummaryProvider);
    // 배너는 부가 안내이므로 조회 중이거나 실패하면 표시하지 않는다.
    final report = ref.watch(reportBannerProvider).value;
    void pending() => showReplyToast(context, '준비 중인 기능이에요.');
    final name = home.storeName.trim();
    return ListView(
      padding: EdgeInsets.only(
        top: 8,
        bottom: 40 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ReplyAppBar.home(
                onTicket: widget.onTicket ?? pending,
                onNotification:
                    widget.onNotification ??
                    () => showNotificationSheet(
                      context,
                      onOpenReport: switch (widget.onReport) {
                        final open? => (month) => open(
                          YearMonth(month.year, month.month),
                        ),
                        null => null,
                      },
                      onNoticeEdit: widget.onNoticeEdit,
                      onShowUsage: () {
                        final target = _usageKey.currentContext;
                        if (target != null && target.mounted) {
                          Scrollable.ensureVisible(
                            target,
                            duration: const Duration(milliseconds: 250),
                          );
                        }
                      },
                    ),
                notificationBadge:
                    widget.notificationBadge ?? const NotificationBadge(),
              ),
              const SizedBox(height: 18),
              Text(
                name.isEmpty ? '사장님,' : '$name 사장님,',
                style: ReplyTextStyles.bodyML.copyWith(
                  color: ReplyColors.gray800,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                '${home.month}월도 답글 걱정 없이!',
                style: ReplyTextStyles.titleSBold.copyWith(
                  color: ReplyColors.black,
                ),
              ),
              const SizedBox(height: 24),
              HomeUsageCards(
                key: _usageKey,
                remaining: home.remaining,
                refillDate: home.refillDate,
                onUsage: widget.onUsage ?? pending,
              ),
              KeyboardBanner(onTap: widget.onKeyboardSetup ?? pending),
              if (report != null) ...[
                const SizedBox(height: 24),
                _ReportBanner(
                  month: report.month,
                  onTap: () => switch (widget.onReport) {
                    final open? => open(report),
                    null => pending(),
                  },
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 32),
        const ColoredBox(
          color: ReplyColors.gray100,
          child: SizedBox(height: 13),
        ),
        // 링크 터치 영역이 원본 제목보다 위아래로 7씩 크다.
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 25, 20, 0),
          child: HomeNoticeSection(
            notices: home.notices,
            onEdit: widget.onNoticeEdit ?? pending,
            onAdd: widget.onNoticeAdd ?? pending,
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 21, 20, 0),
          child: RecentRepliesSection(
            onGuide: widget.onKeyboardGuide ?? pending,
          ),
        ),
      ],
    );
  }
}

class _ReportBanner extends StatelessWidget {
  const _ReportBanner({required this.month, required this.onTap});
  final int month;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Material(
    color: ReplyColors.black,
    borderRadius: ReplyRadius.r20,
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          spacing: 16,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 4,
                children: [
                  Text(
                    '$month월 리포트가 도착했어요',
                    style: ReplyTextStyles.bodyLBold.copyWith(
                      color: ReplyColors.white,
                    ),
                  ),
                  Text(
                    '한 달 동안 받은 칭찬과 아쉬운 점을 정리했어요',
                    style: ReplyTextStyles.bodyS.copyWith(
                      color: ReplyColors.gray200,
                    ),
                  ),
                ],
              ),
            ),
            const DecoratedBox(
              decoration: BoxDecoration(
                color: ReplyColors.white,
                shape: BoxShape.circle,
              ),
              child: Padding(
                padding: EdgeInsets.all(8),
                child: ReplyIcon(
                  ReplyGlyph.chevron,
                  size: 20,
                  color: ReplyColors.black,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
