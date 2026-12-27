import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../domain/models/app_notification.dart';
import '../../core/reply_buttons.dart';
import '../../core/reply_feedback.dart';
import '../../core/reply_icon.dart';
import '../../core/reply_tokens.dart';
import '../view_models/notification_view_model.dart';
import 'notification_item.dart';

class NotificationBadge extends ConsumerWidget {
  const NotificationBadge({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      ref.watch(hasUnreadNotificationsProvider)
      ? Semantics(
          container: true,
          label: '읽지 않은 알림 있음',
          child: const DecoratedBox(
            decoration: BoxDecoration(
              color: ReplyColors.main500,
              shape: BoxShape.circle,
            ),
            child: SizedBox.square(dimension: 8),
          ),
        )
      : const SizedBox.shrink();
}

final _openSheets = <NavigatorState>{};

Future<void> showNotificationSheet(
  BuildContext context, {
  ValueChanged<DateTime>? onOpenReport,
  VoidCallback? onShowUsage,
  VoidCallback? onNoticeEdit,
}) async {
  final navigator = Navigator.of(context, rootNavigator: true);
  if (!_openSheets.add(navigator)) return;
  final AppNotification? item;
  try {
    item = await showModalBottomSheet<AppNotification>(
      context: context,
      useRootNavigator: true,
      useSafeArea: false,
      isScrollControlled: true,
      enableDrag: false,
      showDragHandle: false,
      backgroundColor: Colors.transparent,
      barrierColor: const Color(0x73000000),
      elevation: 0,
      // 모달이 제거한 상단 여백을 복원하고 배경은 상태 표시줄까지 그린다.
      builder: (context) => MediaQuery.fromView(
        view: View.of(context),
        child: const NotificationSheet(),
      ),
    );
  } finally {
    _openSheets.remove(navigator);
  }
  if (!context.mounted || item == null) return;
  final month = item.reportMonth;
  switch (item.type) {
    case NotificationType.monthlyReport:
      if (month != null && onOpenReport != null) return onOpenReport(month);
    case NotificationType.noticeExpired:
      if (onNoticeEdit != null) return onNoticeEdit();
    case NotificationType.serviceNotice:
      return;
    case NotificationType.adReward ||
        NotificationType.monthlyRefill ||
        NotificationType.creditLow ||
        NotificationType.creditExhausted:
      if (onShowUsage != null) return onShowUsage();
  }
  ScaffoldMessenger.of(context).showSnackBar(
    const SnackBar(
      backgroundColor: Colors.transparent,
      elevation: 0,
      content: Center(
        heightFactor: 1,
        child: ReplyToast(message: '이동할 화면이 없어요.'),
      ),
    ),
  );
}

class NotificationSheet extends ConsumerStatefulWidget {
  const NotificationSheet({super.key});

  @override
  ConsumerState<NotificationSheet> createState() => _NotificationSheetState();
}

class _NotificationSheetState extends ConsumerState<NotificationSheet> {
  static const _dismissDistance = 48.0;
  static const _heightRatio = 591 / 844;
  static const _duration = Duration(milliseconds: 230);
  final _controller = DraggableScrollableController();
  double _pull = 0;
  bool _startedAtBase = false;
  bool _saving = false;
  bool _failed = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _dismiss() {
    if (ModalRoute.isCurrentOf(context) == true) Navigator.pop(context);
  }

  void _snap(double base, double velocity) {
    if (_startedAtBase && _pull > _dismissDistance) return _dismiss();
    final expand = velocity.abs() > 350
        ? velocity < 0
        : _controller.size > (1 + base) / 2;
    _controller.animateTo(
      expand ? 1 : base,
      duration: _duration,
      curve: Curves.easeOutCubic,
    );
  }

  Future<void> _read([AppNotification? item]) async {
    if (_saving || ModalRoute.isCurrentOf(context) != true) return;
    setState(() {
      _saving = true;
      _failed = false;
    });
    final vm = ref.read(notificationsProvider.notifier);
    final result = await (item == null ? vm.markAllRead() : vm.markRead(item));
    if (!mounted || ModalRoute.isCurrentOf(context) != true) return;
    if (item != null &&
        item.type != NotificationType.serviceNotice &&
        result == ReadResult.success) {
      Navigator.pop(context, item);
      return;
    }
    setState(() {
      _saving = false;
      _failed = result == ReadResult.failed;
    });
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(notificationsProvider);
    final window = ref.watch(notificationWindowProvider);
    final items = data.value ?? const <AppNotification>[];
    final groups = <NotificationGroup, List<AppNotification>>{};
    for (final item in items) {
      final group = window.groupOf(item);
      if (group != null) (groups[group] ??= []).add(item);
    }
    final allowAll = !_saving && ref.watch(hasUnreadNotificationsProvider);
    final slivers = [
      if (groups.isEmpty)
        _status(data)
      else ...[
        for (final entry in groups.entries)
          _group(entry.value, entry.key, window),
        SliverToBoxAdapter(
          child: SizedBox(height: MediaQuery.paddingOf(context).bottom),
        ),
      ],
    ];
    final top = MediaQuery.paddingOf(context).top;
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxHeight = constraints.maxHeight;
        const base = _heightRatio;
        return DraggableScrollableSheet(
          controller: _controller,
          initialChildSize: base,
          minChildSize: base,
          expand: false,
          snap: true,
          snapAnimationDuration: _duration,
          shouldCloseOnMinExtent: false,
          builder: (context, scroll) => Listener(
            onPointerDown: (_) {
              _startedAtBase = _controller.size <= base + .001;
              _pull = 0;
            },
            child: _surface(maxHeight, top, allowAll, [
              if (_failed)
                Semantics(
                  liveRegion: true,
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    child: Text(
                      '읽음 처리에 실패했어요. 다시 눌러 주세요.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              Expanded(
                child: NotificationListener<OverscrollNotification>(
                  onNotification: _overscroll,
                  child: CustomScrollView(
                    controller: scroll,
                    physics: const ClampingScrollPhysics(
                      parent: AlwaysScrollableScrollPhysics(),
                    ),
                    slivers: slivers,
                  ),
                ),
              ),
            ]),
          ),
        );
      },
    );
  }

  // 드래그 중 헤더와 배경만 갱신하고 목록과 스크롤 위치는 유지한다.
  Widget _surface(
    double maxHeight,
    double top,
    bool allowAll,
    List<Widget> content,
  ) {
    return LayoutBuilder(
      builder: (context, bounds) {
        final progress =
            ((bounds.maxHeight / maxHeight - _heightRatio) / (1 - _heightRatio))
                .clamp(0.0, 1.0);
        return Material(
          color: ReplyColors.white,
          animationDuration: Duration.zero,
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(24 * (1 - progress)),
          ),
          clipBehavior: Clip.antiAlias,
          child: SafeArea(
            top: false,
            bottom: false,
            child: Column(
              children: [
                Padding(
                  padding: EdgeInsets.only(top: top * progress),
                  child: _draggableHeader(
                    _heightRatio,
                    maxHeight,
                    allowAll,
                    progress,
                  ),
                ),
                ...content,
              ],
            ),
          ),
        );
      },
    );
  }

  bool _overscroll(OverscrollNotification event) {
    // 최대 높이에서 시작한 한 번의 드래그는 기본 높이까지만 내린다.
    if (_startedAtBase && event.dragDetails != null && event.overscroll < 0) {
      _pull -= event.overscroll;
      if (_pull > _dismissDistance) _dismiss();
    }
    return false;
  }

  Widget _draggableHeader(
    double base,
    double maxHeight,
    bool allowAll,
    double progress,
  ) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onVerticalDragUpdate: (details) {
      final dy = details.delta.dy;
      final next = (_controller.size - dy / maxHeight).clamp(base, 1.0);
      _pull = next == base ? _pull + dy : 0;
      _controller.jumpTo(next);
    },
    onVerticalDragEnd: (d) => _snap(base, d.primaryVelocity ?? 0),
    onVerticalDragCancel: () {
      if (_controller.isAttached &&
          _controller.size > base &&
          _controller.size < 1) {
        _snap(base, 0);
      }
    },
    child: _Header(
      progress: progress,
      onBack: _dismiss,
      onReadAll: allowAll ? _read : null,
    ),
  );

  Widget _status(AsyncValue<List<AppNotification>> data) => SliverFillRemaining(
    hasScrollBody: false,
    child: SafeArea(
      top: false,
      child: Center(
        child: data.when(
          skipLoadingOnRefresh: false,
          loading: () => const CircularProgressIndicator(),
          error: (_, _) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('알림을 불러오지 못했어요.'),
              ReplyButton.text(
                label: '다시 시도',
                onPressed: () => ref.invalidate(notificationsProvider),
              ),
            ],
          ),
          data: (_) => const _Empty(),
        ),
      ),
    ),
  );

  Widget _group(
    List<AppNotification> items,
    NotificationGroup group,
    NotificationWindow window,
  ) => SliverList.builder(
    itemCount: items.length + 1,
    itemBuilder: (_, index) {
      if (index == 0) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 6),
          child: Text(
            switch (group) {
              NotificationGroup.today => '오늘',
              NotificationGroup.previousWeek =>
                '이전 ${NotificationWindow.recentDays}일',
              NotificationGroup.older => '오래된 알림',
            },
            style: ReplyTextStyles.bodySMedium.copyWith(
              color: ReplyColors.gray400,
            ),
          ),
        );
      }
      final item = items[index - 1];
      return NotificationItem(
        key: ValueKey(item.id),
        item: item,
        time: window.timeLabel(item),
        onTap: _saving ? null : () => _read(item),
      );
    },
  );
}

class _Header extends StatelessWidget {
  const _Header({
    required this.progress,
    required this.onBack,
    required this.onReadAll,
  });
  final double progress;
  final VoidCallback onBack;
  final VoidCallback? onReadAll;

  @override
  Widget build(BuildContext context) {
    final collapsed = 1 - progress;
    return Stack(
      alignment: Alignment.topCenter,
      children: [
        if (collapsed > 0)
          Positioned(
            top: 10,
            child: Opacity(
              opacity: collapsed,
              child: const DecoratedBox(
                decoration: BoxDecoration(
                  color: ReplyColors.gray200,
                  borderRadius: BorderRadius.all(Radius.circular(2)),
                ),
                child: SizedBox(width: 36, height: 4),
              ),
            ),
          ),
        Padding(
          padding: EdgeInsets.only(
            top: 30 * collapsed + 8 * progress,
            bottom: 12 * collapsed + 8 * progress,
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (progress > .5)
                Positioned(
                  left: 12,
                  child: IgnorePointer(
                    ignoring: progress < 1,
                    child: Opacity(
                      opacity: 2 * progress - 1,
                      child: IconButton(
                        tooltip: '뒤로가기',
                        onPressed: onBack,
                        style: IconButton.styleFrom(
                          minimumSize: const Size.square(40),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          padding: EdgeInsets.zero,
                        ),
                        icon: const ReplyIcon(ReplyGlyph.back),
                      ),
                    ),
                  ),
                ),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 20 * collapsed),
                child: Align(
                  heightFactor: 1,
                  alignment: Alignment(-collapsed, 0),
                  child: Text(
                    '알림',
                    style: TextStyle.lerp(
                      ReplyTextStyles.bodyLBold,
                      ReplyTextStyles.bodyMLBold,
                      progress,
                    )!.copyWith(color: ReplyColors.black),
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsets.only(right: 20 * collapsed + 12 * progress),
                child: Align(
                  heightFactor: 1,
                  alignment: Alignment.centerRight,
                  child: ReplyButton.text(label: '모두 읽음', onPressed: onReadAll),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(20),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      spacing: 6,
      children: [
        Text(
          '아직 받은 알림이 없어요',
          textAlign: TextAlign.center,
          style: ReplyTextStyles.bodyMBold.copyWith(color: ReplyColors.black),
        ),
        Text(
          '리포트가 도착하거나 AI 답글이 채워지면\n여기서 알려 드릴게요',
          textAlign: TextAlign.center,
          style: ReplyTextStyles.bodyS.copyWith(color: ReplyColors.gray600),
        ),
      ],
    ),
  );
}
