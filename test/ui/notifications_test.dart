import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reply/app/reply_app.dart';
import 'package:reply/data/clock.dart';
import 'package:reply/data/repositories/notification_repository.dart';
import 'package:reply/data/services/report_arrival_store.dart';
import 'package:reply/domain/models/app_notification.dart';
import 'package:reply/domain/models/monthly_report.dart';
import 'package:reply/ui/core/reply_buttons.dart';
import 'package:reply/ui/core/reply_feedback.dart';
import 'package:reply/ui/core/reply_navigation.dart';
import 'package:reply/ui/core/reply_theme.dart';
import 'package:reply/ui/core/reply_tokens.dart';
import 'package:reply/ui/history/reply_history_view_model.dart';
import 'package:reply/ui/home/home_screen.dart';
import 'package:reply/ui/home/home_view_model.dart';
import 'package:reply/ui/home/view_models/notification_view_model.dart';
import 'package:reply/ui/home/widgets/home_usage_cards.dart';
import 'package:reply/ui/home/widgets/notification_item.dart';
import 'package:reply/ui/home/widgets/notification_sheet.dart';
import 'package:reply/ui/report/view_models/report_view_model.dart';
import 'package:reply/ui/report/views/monthly_report_screen.dart';

import '../mock_reply_repository.dart';
import '../mock_repositories.dart';
import '../report_support.dart';
import 'core/widget_support.dart';

final now = DateTime.utc(2026, 12, 25, 3);
final sheet = find.byType(DraggableScrollableSheet);
final list = find.descendant(
  of: sheet,
  matching: find.byType(CustomScrollView),
);
final badge = find.bySemanticsLabel('읽지 않은 알림 있음');
final all = find.widgetWithText(ReplyButton, '모두 읽음');

final swipedDelete = find.widgetWithText(TextButton, '삭제');

AppNotification sample(
  int i, {
  DateTime? at,
  bool long = false,
  bool unread = true,
}) => AppNotification(
  id: 'sample-$i',
  title: '알림 $i',
  type: NotificationType.adReward,
  description: long ? '한글로 작성한 긴 합성 알림 예시입니다. ' * 5 : '알림 내용',
  occurredAt: at ?? now.subtract(Duration(minutes: i)),
  unread: unread,
);

/// 종류마다 하나씩, 시안(13:12687)과 PM이 정한 문구를 최신순으로 담는다.
final everyType = [
  for (final (type, title, description, age, unread) in const [
    (
      NotificationType.monthlyReport,
      '11월 리포트가 도착했어요',
      '한 달 동안 받은 칭찬과 아쉬운 점을 확인해 보세요',
      Duration.zero,
      true,
    ),
    (
      NotificationType.adReward,
      'AI 답글 5회를 받았어요',
      '광고 보상이 들어왔어요. 지금 남은 답글은 21회예요',
      Duration(hours: 2),
      true,
    ),
    (
      NotificationType.noticeExpired,
      '공지 기간이 끝났어요',
      '‘12월 첫 주 포장 할인’ 공지를 답글에서 뺐어요',
      Duration(days: 1),
      false,
    ),
    (
      NotificationType.feedbackAnswer,
      '문의하신 내용에 답변이 도착했어요',
      '눌러서 답변을 확인해 보세요',
      Duration(days: 2),
      true,
    ),
    (
      NotificationType.serviceNotice,
      '서비스 점검 안내',
      null,
      Duration(days: 3),
      true,
    ),
    (
      NotificationType.creditExhausted,
      'AI 답글을 모두 사용했어요',
      '남은 AI 답글은 0회예요',
      Duration(days: 4),
      true,
    ),
    (
      NotificationType.creditLow,
      'AI 답글이 3회 남았어요',
      '홈에서 남은 AI 답글 횟수를 확인해 보세요',
      Duration(days: 5),
      true,
    ),
    (
      NotificationType.monthlyRefill,
      '12월 AI 답글 30회가 채워졌어요',
      '매월 1일 0시에 다시 채워져요',
      Duration(days: 24),
      false,
    ),
  ])
    AppNotification(
      id: type.name,
      type: type,
      title: title,
      description: description,
      occurredAt: now.subtract(age),
      unread: unread,
      reportMonth: type == NotificationType.monthlyReport ? november : null,
      feedbackId: type == NotificationType.feedbackAnswer ? '41' : null,
    ),
];

/// 서버 대신 알림을 담아 두고 응답 시점과 실패를 조절한다.
class _Repo implements NotificationRepository {
  _Repo(this.items);

  List<AppNotification> items;
  Completer<void>? loading;
  Completer<void>? gate;
  bool failFetch = false;
  bool failSave = false;
  int requests = 0;

  @override
  Future<List<AppNotification>> fetch() async {
    final result = items;
    await loading?.future;
    if (failFetch) throw StateError('조회 실패');
    return result;
  }

  Future<void> _save(
    AppNotification? Function(AppNotification item) change,
  ) async {
    requests++;
    await gate?.future;
    if (failSave) throw StateError('저장 실패');
    items = [for (final item in items) ?change(item)];
  }

  @override
  Future<void> markRead(String id) =>
      _save((item) => item.id == id ? item.asRead() : item);

  /// 서버와 같이 누른 순간까지 온 알림만 읽음으로 바꾼다.
  @override
  Future<void> markAllRead() {
    final ids = {for (final item in items) item.id};
    return _save((item) => ids.contains(item.id) ? item.asRead() : item);
  }

  @override
  Future<void> delete(String id) =>
      _save((item) => item.id == id ? null : item);
}

class _ArrivalStore implements ReportArrivalStore {
  final ready = Completer<bool>();
  final shown = <YearMonth>[];

  @override
  Future<bool> wasShown(ReportArrivalScope scope, YearMonth month) =>
      ready.future;

  @override
  Future<void> markShown(ReportArrivalScope scope, YearMonth month) async {
    shown.add(month);
  }
}

Future<void> launch(
  WidgetTester t,
  NotificationRepository repo, {
  Size size = const Size(390, 844),
  double scale = 1,
  ValueChanged<YearMonth>? report,
  VoidCallback? usage,
  VoidCallback? notice,
  ValueChanged<String>? inquiry,
  bool realApp = false,
  ReportArrivalStore? arrival,
}) async {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = size;
  t.view.padding = const FakeViewPadding(top: 47, bottom: 34);
  t.view.viewPadding = const FakeViewPadding(top: 47, bottom: 34);
  addTearDown(t.view.reset);
  t.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        clockProvider.overrideWithValue(() => now),
        ...mockStoreData(),
        reportRepositoryProvider.overrideWithValue(
          FakeReportRepository(now: () => now),
        ),
        if (arrival != null)
          reportArrivalStoreProvider.overrideWithValue(arrival),
        notificationRepositoryProvider.overrideWithValue(repo),
        notificationWindowProvider.overrideWithValue(NotificationWindow(now)),
      ],
      child: realApp
          ? const ReplyApp(initialLocation: '/')
          : MaterialApp(
              theme: buildReplyTheme(),
              home: Scaffold(
                body: SafeArea(
                  child: Builder(
                    builder: (context) => Align(
                      alignment: Alignment.topCenter,
                      child: ReplyAppBar.home(
                        onTicket: noop,
                        onNotification: () => showNotificationSheet(
                          context,
                          onOpenReport: report,
                          onShowUsage: usage,
                          onNoticeEdit: notice,
                          onOpenInquiry: inquiry,
                        ),
                        notificationBadge: const NotificationBadge(),
                      ),
                    ),
                  ),
                ),
              ),
            ),
    ),
  );
  await t.pumpAndSettle();
}

Future<void> tap(WidgetTester t, Finder finder) async {
  await t.tap(finder);
  await t.pumpAndSettle();
}

Future<void> open(WidgetTester t) => tap(t, find.byTooltip('알림'));

Future<void> swipe(WidgetTester t, Finder target, double x) async {
  await t.timedDrag(target, Offset(x, 0), const Duration(milliseconds: 450));
  await t.pumpAndSettle();
}

Future<void> drag(WidgetTester t, Finder target, double y) async {
  await t.timedDrag(target, Offset(0, y), const Duration(milliseconds: 450));
  await t.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadFont);

  test('한국 시간 0시를 기준으로 오늘과 이전 알림을 나누고 받은 때를 적는다', () {
    final window = NotificationWindow(now);
    final midnight = DateTime.utc(2026, 12, 24, 15);
    for (final (at, isToday, label) in [
      // 기기 시계가 늦으면 아직 오지 않은 시각으로 보인다.
      (now.add(const Duration(minutes: 5)), true, '방금 전'),
      (now, true, '방금 전'),
      (now.subtract(const Duration(minutes: 59)), true, '59분 전'),
      (midnight, true, '12시간 전'),
      (midnight.subtract(const Duration(seconds: 1)), false, '12월 24일'),
      (DateTime.utc(2026, 11, 24, 15), false, '11월 25일'),
    ]) {
      final item = sample(0, at: at);
      expect(window.isToday(item), isToday, reason: '$at');
      expect(window.timeLabel(item), label, reason: '$at');
    }
  });

  testWidgets('이전 알림만 있으면 오늘을 숨기고, 배지와 모두 읽음은 한 달 전체를 따른다', (t) async {
    final repo = _Repo([
      sample(8, at: now.subtract(const Duration(days: 8))),
      sample(30, at: DateTime.utc(2026, 11, 24, 15)),
    ]);
    var visits = 0;
    await launch(t, repo, usage: () => visits++);
    expect(badge, findsOneWidget);
    await open(t);
    expect(find.text('오늘'), findsNothing);
    expect(find.text('이전 알림'), findsOneWidget);
    await tap(t, find.text('알림 8'));
    expect(visits, 1);
    expect(repo.items.map((item) => item.unread), [false, true]);
    expect(badge, findsOneWidget);
    await open(t);
    await tap(t, all);
    expect(repo.items.any((item) => item.unread), isFalse);
    expect(t.widget<ReplyButton>(all).onPressed, isNull);
    await t.tapAt(const Offset(10, 120));
    await t.pumpAndSettle();
    expect(badge, findsNothing);
  });

  group('밀어서 삭제', () {
    testWidgets('밀면 시안(1665:18111)처럼 삭제가 나오고 한 번에 한 줄만 열린다', (t) async {
      var visits = 0;
      final repo = _Repo([sample(0), sample(1)]);
      await launch(t, repo, usage: () => visits++);
      await open(t);
      final row = find.byKey(const ValueKey('sample-1'));
      await swipe(t, find.text('알림 1'), -60);
      final button = t.getRect(swipedDelete);
      expect(
        button,
        t.getRect(row).topRight - const Offset(72, 0) &
            Size(72, t.getSize(row).height),
      );
      expect(t.getTopLeft(find.text('알림 1')).dx, closeTo(0, .1));

      await swipe(t, find.text('알림 0'), -60);
      expect(swipedDelete, findsOneWidget);
      expect(t.getTopLeft(find.text('알림 1')).dx, closeTo(72, .1));
      // 열린 줄은 눌러도 이동하지 않고 닫힌다.
      await tap(t, find.text('알림 0'));
      expect(swipedDelete, findsNothing);
      await swipe(t, find.text('알림 0'), -60);
      await swipe(t, find.text('알림 0'), 60);
      expect(swipedDelete, findsNothing);
      // 절반을 넘기지 않으면 돌아온다.
      await swipe(t, find.text('알림 0'), -25);
      expect(swipedDelete, findsNothing);
      expect(visits, 0);
      expect(repo.requests, 0);
    });

    testWidgets('지우면 목록, 배지, 빈 화면이 바로 바뀐다', (t) async {
      final repo = _Repo([sample(0), sample(1, unread: false)]);
      await launch(t, repo);
      await open(t);
      await swipe(t, find.text('알림 0'), -60);
      await tap(t, swipedDelete);
      expect(find.text('알림 0'), findsNothing);
      expect(badge, findsNothing);
      expect(t.widget<ReplyButton>(all).onPressed, isNull);
      await swipe(t, find.text('알림 1'), -60);
      await tap(t, swipedDelete);
      expect(repo.items, isEmpty);
      expect(find.text('아직 받은 알림이 없어요'), findsOneWidget);
    });

    testWidgets('실패하면 알림을 그대로 두고 다시 지울 수 있다', (t) async {
      final repo = _Repo([sample(0)])
        ..failSave = true
        ..gate = Completer<void>();
      await launch(t, repo, size: const Size(320, 568), scale: 2);
      await open(t);
      await swipe(t, find.text('알림 0'), -60);
      await t.tap(swipedDelete);
      await t.tap(swipedDelete);
      await t.pump();
      expect(repo.requests, 1);
      repo.gate!.complete();
      await t.pumpAndSettle();
      expect(find.textContaining('삭제하지 못했어요'), findsOneWidget);
      expect(find.text('알림 0'), findsOneWidget);
      expect(badge, findsOneWidget);
      repo.failSave = false;
      await tap(t, swipedDelete);
      expect(find.textContaining('삭제하지 못했어요'), findsNothing);
      expect(find.text('아직 받은 알림이 없어요'), findsOneWidget);
      expect(t.takeException(), isNull);
    });

    testWidgets('음성 안내에서는 밀지 않고 지운다', (t) async {
      final repo = _Repo([sample(0), sample(1)]);
      await launch(t, repo);
      await open(t);
      const delete = CustomSemanticsAction(label: '삭제');
      expect(
        t.getSemantics(find.text('알림 1')),
        isSemantics(
          isButton: true,
          hasTapAction: true,
          customActions: const [delete],
        ),
      );
      t.semantics.customAction(find.semantics.byLabel(RegExp('알림 1')), delete);
      await t.pumpAndSettle();
      expect(repo.items.single.id, 'sample-0');
      expect(find.text('알림 1'), findsNothing);
    });
  });

  testWidgets('앱으로 돌아오거나 알림을 열면 새로 온 알림까지 받는다', (t) async {
    final repo = _Repo([]);
    await launch(t, repo);
    expect(badge, findsNothing);
    repo.items = [sample(1)];
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pumpAndSettle();
    expect(badge, findsOneWidget);
    repo.items = [sample(0), ...repo.items];
    await open(t);
    expect(find.text('알림 0'), findsOneWidget);
    expect(find.text('알림 1'), findsOneWidget);
  });

  testWidgets('새로 받지 못하면 받아 둔 알림을 보여 준다', (t) async {
    final repo = _Repo([sample(0)]);
    await launch(t, repo);
    repo.failFetch = true;
    await open(t);
    expect(find.text('알림 0'), findsOneWidget);
    expect(badge, findsOneWidget);
  });

  testWidgets('읽기 전에 받기 시작한 늦은 목록이 읽음을 되돌리지 않는다', (t) async {
    final repo = _Repo([sample(0)]);
    await launch(t, repo);
    final slow = repo.loading = Completer<void>();
    await open(t);
    repo.loading = null;
    await tap(t, all);
    slow.complete();
    await t.pumpAndSettle();
    expect(t.widget<ReplyButton>(all).onPressed, isNull);
    expect(badge, findsNothing);
  });

  for (final before in [true, false]) {
    final rule = before ? '누르기 전에 온 알림까지 읽음으로 바꾼다' : '누른 뒤에 온 알림은 안 읽은 채로 둔다';
    testWidgets('모두 읽음은 $rule', (t) async {
      final repo = _Repo([sample(1)])..gate = Completer<void>();
      await launch(t, repo);
      await open(t);
      void arrive() => repo.items = [sample(0), ...repo.items];
      if (before) arrive();
      await t.tap(all);
      await t.pump();
      if (!before) arrive();
      // 저장이 끝나기 전에 앱으로 돌아와 새 알림을 먼저 받는다.
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.pumpAndSettle();
      expect(find.text('알림 0'), findsOneWidget);
      repo.gate!.complete();
      await t.pumpAndSettle();
      expect(badge, before ? findsNothing : findsOneWidget);
      expect(t.widget<ReplyButton>(all).onPressed, before ? isNull : isNotNull);
    });
  }

  for (final count in [0, 1, 4, 24]) {
    testWidgets('$count건 기본 높이, 핸들 스냅, 목록 축소, 아래로 닫기', (t) async {
      await launch(t, _Repo(List.generate(count, sample)));
      await open(t);
      expect(t.getSize(sheet).height, closeTo(591, .1));
      expect(t.getTopLeft(sheet).dy, closeTo(253, .1));
      final handle = find.descendant(
        of: sheet,
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is SizedBox && widget.width == 36 && widget.height == 4,
        ),
      );
      final back = find.byTooltip('뒤로가기');
      expect(handle, findsOneWidget);
      expect(back, findsNothing);
      expect(t.getTopLeft(find.text('알림')).dx, closeTo(20, .1));
      expect(t.widget<ReplyButton>(all).onPressed == null, count == 0);
      if (count == 0) expect(find.text('아직 받은 알림이 없어요'), findsOneWidget);
      await drag(t, find.text('알림'), -160);
      expect(t.getTopLeft(sheet).dy, closeTo(0, .1));
      expect(handle, findsNothing);
      expect(back.hitTestable(), findsOneWidget);
      expect(t.getCenter(find.text('알림')), const Offset(195, 75));
      expect(t.getCenter(back), const Offset(32, 75));
      expect(t.getTopRight(all).dx, closeTo(378, .1));
      expect(t.getTopLeft(list).dy, closeTo(103, .1));
      expect(t.widget<ReplyButton>(all).onPressed == null, count == 0);
      final surface = t
          .widgetList<Material>(
            find.ancestor(of: list, matching: find.byType(Material)),
          )
          .first;
      expect(surface.color, ReplyColors.white);
      expect(surface.borderRadius, BorderRadius.zero);
      await tap(t, back);
      expect(sheet, findsNothing);
      expect(find.byTooltip('알림').hitTestable(), findsOneWidget);
      await open(t);
      expect(t.getSize(sheet).height, closeTo(591, .1));
      expect(handle, findsOneWidget);
      expect(back, findsNothing);
      await drag(t, find.text('알림'), -200);
      await drag(t, list, 230);
      expect(t.getSize(sheet).height, closeTo(591, .1));
      expect(handle, findsOneWidget);
      expect(back, findsNothing);
      await drag(t, list, -180);
      expect(t.getTopLeft(sheet).dy, closeTo(0, .1));
      await drag(t, find.text('알림'), 190);
      expect(t.getSize(sheet).height, closeTo(591, .1));
      await drag(t, list, 115);
      expect(sheet, findsNothing);
    });
  }

  testWidgets('목록을 스크롤하고 헤더 드래그로 축소해도 위치와 읽음 상태를 보존한다', (t) async {
    await launch(t, _Repo(List.generate(24, sample)));
    await open(t);
    await drag(t, find.text('알림'), -230);
    await tap(t, all);
    await drag(t, list, -140);
    final scrollable = find.descendant(
      of: list,
      matching: find.byType(Scrollable),
    );
    final pos = t.state<ScrollableState>(scrollable).position;
    final offset = pos.pixels;
    expect(offset, greaterThan(0));
    await drag(t, find.text('알림'), 230);
    expect(t.getSize(sheet).height, closeTo(591, .1));
    expect(t.widget<ReplyButton>(all).onPressed, isNull);
    await drag(t, find.text('알림'), -230);
    expect(
      t.state<ScrollableState>(scrollable).position.pixels,
      closeTo(offset, .1),
    );
    expect(find.byTooltip('뒤로가기'), findsOneWidget);
  });

  testWidgets('미완료 드래그는 가까운 높이로 복귀하고 핸들로 닫힌다', (t) async {
    await launch(t, _Repo([]));
    await open(t);
    final g = await t.startGesture(t.getTopLeft(sheet) + const Offset(195, 12));
    await g.moveBy(const Offset(0, -30));
    await g.moveBy(const Offset(0, -45));
    await t.pump(const Duration(milliseconds: 300));
    expect(t.getSize(sheet).height, inExclusiveRange(591, 844));
    await g.up();
    await t.pumpAndSettle();
    expect(t.getSize(sheet).height, closeTo(591, .1));
    await drag(t, find.text('알림'), 120);
    expect(sheet, findsNothing);
  });

  testWidgets('목록 조회 중에는 빈 상태를 표시하지 않고 빈 시트도 작은 화면에서 확장된다', (t) async {
    final repo = _Repo([])..loading = Completer<void>();
    await launch(t, repo, size: const Size(320, 568), scale: 2);
    await t.tap(find.byTooltip('알림'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 500));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('아직 받은 알림이 없어요'), findsNothing);
    repo.loading!.complete();
    await t.pumpAndSettle();
    expect(find.text('아직 받은 알림이 없어요'), findsOneWidget);
    expect(t.getSize(sheet).height, closeTo(568 * 591 / 844, .1));
    await drag(t, list, -180);
    expect(t.getTopLeft(sheet).dy, closeTo(0, .1));
    expect(t.takeException(), isNull);
  });

  testWidgets('일괄 처리 중 시트를 닫고 다시 열어도 중복 전송되지 않는다', (t) async {
    final repo = _Repo([sample(0)])..gate = Completer<void>();
    await launch(t, repo);
    await open(t);
    await tap(t, all);
    await t.tapAt(const Offset(30, 100));
    await t.pumpAndSettle();
    await open(t);
    await tap(t, all);
    expect(repo.requests, 1);
    repo.gate!.complete();
    await t.pumpAndSettle();
    expect(t.widget<ReplyButton>(all).onPressed, isNull);
    expect(repo.items.single.unread, isFalse);
  });

  testWidgets('목록 아래에서 실패한 읽음 안내가 보이고 같은 항목을 재시도한다', (t) async {
    final repo = _Repo(List.generate(24, sample))..failSave = true;
    await launch(t, repo, size: const Size(320, 568), scale: 2);
    await open(t);
    await drag(t, find.text('알림'), -210);
    final scrollable = find.descendant(
      of: list,
      matching: find.byType(Scrollable),
    );
    final last = find.text('알림 23');
    await t.scrollUntilVisible(last, 300, scrollable: scrollable);
    await t.pumpAndSettle();
    await tap(t, last);
    expect(find.textContaining('읽음 처리에 실패').hitTestable(), findsOneWidget);
    expect(repo.items.last.unread, isTrue);
    repo.failSave = false;
    await t.ensureVisible(last);
    await t.pumpAndSettle();
    await tap(t, last);
    expect(repo.items.last.unread, isFalse);
  });

  for (final compact in [false, true]) {
    testWidgets('알림 8종의 제목·설명·아이콘과 모두 읽음 (작은 화면 및 2배 확대: $compact)', (t) async {
      const icons = {
        NotificationType.monthlyReport: 'report',
        NotificationType.adReward: 'refill',
        NotificationType.monthlyRefill: 'refill',
        NotificationType.noticeExpired: 'megaphone',
        NotificationType.creditLow: 'refill',
        NotificationType.creditExhausted: 'refill',
        NotificationType.serviceNotice: 'megaphone',
        NotificationType.feedbackAnswer: 'megaphone',
      };
      final repo = _Repo(everyType);
      expect(
        everyType.map((item) => item.type),
        unorderedEquals(NotificationType.values),
      );
      await launch(
        t,
        repo,
        size: compact ? const Size(320, 568) : const Size(390, 844),
        scale: compact ? 2 : 1,
      );
      expect(badge, findsOneWidget);
      await open(t);
      await drag(t, find.text('알림'), -240);
      final scrollable = find.descendant(
        of: list,
        matching: find.byType(Scrollable),
      );
      for (final item in everyType) {
        final row = find.byKey(ValueKey(item.id));
        await t.scrollUntilVisible(row, 160, scrollable: scrollable);
        await t.pumpAndSettle();
        expect(
          find.descendant(of: row, matching: find.text(item.title)),
          findsOneWidget,
        );
        expect(
          find.descendant(of: row, matching: find.byType(Text)),
          findsNWidgets(item.description == null ? 2 : 3),
        );
        if (item.description case final text?) {
          expect(
            find.descendant(of: row, matching: find.text(text)),
            findsOneWidget,
          );
        }
        final image = t.widget<Image>(
          find.descendant(of: row, matching: find.byType(Image)),
        );
        expect(
          (image.image as AssetImage).assetName,
          'assets/ui/notification_${icons[item.type]}.png',
        );
      }
      await tap(t, all);
      expect(t.widget<ReplyButton>(all).onPressed, isNull);
      expect(repo.items.every((e) => !e.unread), isTrue);
      await drag(t, find.text('알림'), 240);
      await t.tapAt(const Offset(10, 90));
      await t.pumpAndSettle();
      expect(sheet, findsNothing);
      expect(badge, findsNothing);
      expect(t.takeException(), isNull);
    });
  }

  for (final type in [
    NotificationType.creditLow,
    NotificationType.creditExhausted,
    NotificationType.serviceNotice,
  ]) {
    testWidgets('$type 개별 읽음 후 배지와 이동 대상이 일치하며 다시 눌러도 중복 전송하지 않는다', (t) async {
      final item = everyType.singleWhere((item) => item.type == type);
      final repo = _Repo([item]);
      final visits = <String>[];
      await launch(
        t,
        repo,
        report: (_) => visits.add('report'),
        notice: () => visits.add('notice'),
        usage: () => visits.add('usage'),
      );
      expect(badge, findsOneWidget);
      await open(t);
      for (var i = 0; i < 2; i++) {
        await tap(t, find.text(item.title));
        expect(repo.requests, 1);
        expect(repo.items.single.unread, isFalse);
        if (type == NotificationType.serviceNotice) {
          expect(sheet, findsOneWidget);
          expect(visits, isEmpty);
          expect(find.byType(SnackBar), findsNothing);
          expect(
            t
                .widget<NotificationItem>(find.byType(NotificationItem))
                .item
                .unread,
            isFalse,
          );
          expect(t.widget<ReplyButton>(all).onPressed, isNull);
          await t.tapAt(const Offset(10, 120));
          await t.pumpAndSettle();
        } else {
          expect(visits, List.filled(i + 1, 'usage'));
        }
        expect(sheet, findsNothing);
        expect(badge, findsNothing);
        if (i == 0) await open(t);
      }
    });
  }

  testWidgets('혼합 읽음 상태, 리포트 연월 전달, 재진입 및 전체 읽음', (t) async {
    final months = <YearMonth>[];
    final repo = _Repo([
      for (final item in everyType)
        if (item.type == NotificationType.monthlyReport ||
            item.type == NotificationType.adReward ||
            !item.unread)
          item,
    ]);
    await launch(t, repo, report: months.add);
    expect(t.getSize(find.byType(NotificationBadge)), const Size.square(8));
    await open(t);
    expect(find.text('오늘'), findsOneWidget);
    expect(find.text('이전 알림'), findsOneWidget);
    expect(find.text('2시간 전'), findsOneWidget);
    Finder unread() => find.descendant(
      of: find.byType(NotificationItem),
      matching: find.byWidgetPredicate(
        (w) => w is Material && w.color == ReplyColors.main50,
      ),
    );
    expect(unread(), findsNWidgets(2));
    await tap(t, find.byKey(const ValueKey('monthlyReport')));
    expect(months, [november]);
    expect(badge, findsOneWidget);
    await open(t);
    expect(unread(), findsOneWidget);
    await tap(t, all);
    expect(t.widget<ReplyButton>(all).onPressed, isNull);
    expect(unread(), findsNothing);
    await t.tapAt(const Offset(10, 120));
    await t.pumpAndSettle();
    expect(sheet, findsNothing);
    expect(badge, findsNothing);
    await open(t);
    expect(unread(), findsNothing);
    expect(repo.items.every((e) => !e.unread), isTrue);
  });

  testWidgets('종류마다 정한 화면으로 이동하고 읽은 알림은 다시 읽지 않는다', (t) async {
    final repo = _Repo(everyType);
    final visits = <String>[];
    await launch(
      t,
      repo,
      usage: () => visits.add('usage'),
      notice: () => visits.add('notice'),
      inquiry: (id) => visits.add('inquiry $id'),
    );
    for (final id in [
      'adReward',
      'noticeExpired',
      'feedbackAnswer',
      'monthlyRefill',
    ]) {
      await open(t);
      await drag(t, find.text('알림'), -230);
      final row = find.byKey(ValueKey(id));
      await t.scrollUntilVisible(
        row,
        200,
        scrollable: find.descendant(
          of: list,
          matching: find.byType(Scrollable),
        ),
      );
      await t.pumpAndSettle();
      await tap(t, row);
    }
    expect(visits, ['usage', 'notice', 'inquiry 41', 'usage']);
    expect(repo.requests, 2);
  });

  testWidgets('조회 실패·재시도, 단건 및 일괄 실패 시 원상 유지, 대상 부재 안내', (t) async {
    final repo = _Repo([sample(0), sample(1)])..failFetch = true;
    await launch(t, repo);
    await open(t);
    expect(find.text('알림을 불러오지 못했어요.'), findsOneWidget);
    repo.failFetch = false;
    await tap(t, find.text('다시 시도'));
    expect(
      t.getTopLeft(find.text('알림 0')).dy,
      lessThan(t.getTopLeft(find.text('알림 1')).dy),
    );
    repo.failSave = true;
    for (final target in [all, find.text('알림 0')]) {
      await tap(t, target);
      expect(find.textContaining('읽음 처리에 실패'), findsOneWidget);
      expect(repo.items.every((e) => e.unread), isTrue);
      expect(t.widget<ReplyButton>(all).onPressed, isNotNull);
    }
    repo.failSave = false;
    await tap(t, find.text('알림 0'));
    expect(find.text('이동할 화면이 없어요.'), findsOneWidget);
    expect(repo.items.where((e) => e.unread).length, 1);
  });

  testWidgets('연속 열기·단건 탭·전체 읽음은 진행 중 한 번만 요청하고 이동한다', (t) async {
    final repo = _Repo([sample(0)])..gate = Completer<void>();
    var visits = 0;
    await launch(t, repo, usage: () => visits++);
    final bell = t.widget<IconButton>(find.byType(IconButton).last);
    bell.onPressed!();
    bell.onPressed!();
    await t.pumpAndSettle();
    expect(sheet, findsOneWidget);
    await t.tap(find.text('알림 0'));
    await t.tap(find.text('알림 0'));
    await t.tap(find.text('모두 읽음'));
    await t.pump();
    expect(repo.requests, 1);
    expect(visits, 0);
    repo.gate!.complete();
    await t.pumpAndSettle();
    expect(visits, 1);
    expect(sheet, findsNothing);
  });

  for (final delayed in [true, false]) {
    testWidgets('리포트 팝업과 시트는 겹치지 않고 알림의 연월로 한 번 이동한다 (응답 지연 $delayed)', (
      t,
    ) async {
      final store = _ArrivalStore();
      if (!delayed) store.ready.complete(false);
      // 배너의 직전 월과 다른 연월을 선택해 알림의 값이 전달되는지 확인한다.
      final repo = _Repo([
        AppNotification(
          id: 'report',
          type: NotificationType.monthlyReport,
          title: '10월 리포트',
          description: '월별 요약',
          occurredAt: now,
          unread: true,
          reportMonth: october,
        ),
      ])..gate = Completer<void>();
      await launch(t, repo, realApp: true, arrival: store);
      if (!delayed) {
        expect(find.byType(ReplyDialog), findsOneWidget);
        expect(find.byTooltip('알림').hitTestable(), findsNothing);
        await tap(t, find.text('다음에 볼게요'));
      }
      expect(repo.items.single.unread, isTrue);
      await open(t);
      if (delayed) store.ready.complete(false);
      await t.pumpAndSettle();
      expect(find.byType(ReplyDialog), findsNothing);
      expect(sheet, findsOneWidget);
      final item = find.descendant(of: sheet, matching: find.text('10월 리포트'));
      await t.tap(item);
      await t.tap(item);
      expect(repo.requests, 1);
      repo.gate!.complete();
      await t.pumpAndSettle();
      expect(repo.items.single.unread, isFalse);
      expect(
        store.shown,
        // 팝업으로 알린 달과 알림으로 연 달이다.
        [if (!delayed) november, october],
      );
      expect(sheet, findsNothing);
      final screen = find.byType(MonthlyReportScreen);
      expect(t.widget<MonthlyReportScreen>(screen).initialMonth, october);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(screen, findsNothing);
      expect(find.byType(HomeScreen), findsOneWidget);
      expect(badge, findsNothing);
    });
  }

  for (final type in [
    NotificationType.adReward,
    NotificationType.monthlyRefill,
    NotificationType.creditLow,
    NotificationType.creditExhausted,
  ]) {
    testWidgets('사용량 회귀: $type 시트가 열린 동안 홈이 재빌드돼도 카드로 이동한다', (t) async {
      final repo = _Repo([
        AppNotification(
          id: 'usage',
          type: type,
          title: '사용량 알림',
          description: '남은 답글 확인',
          occurredAt: now,
          unread: true,
        ),
      ])..gate = Completer<void>();
      await launch(
        t,
        repo,
        realApp: true,
        size: const Size(390, 568),
        arrival: _ArrivalStore()..ready.complete(true),
      );
      final card = find.byType(HomeUsageCards, skipOffstage: false);
      final viewport = find
          .descendant(
            of: find.byType(HomeScreen),
            matching: find.byType(ListView),
          )
          .first;
      final scroll = Scrollable.of(t.element(card)).position;
      final top = t.getTopLeft(viewport).dy;
      final target = scroll.pixels + t.getTopLeft(card).dy - top;
      scroll.jumpTo(target + t.getSize(card).height + 8);
      await t.pumpAndSettle();
      expect(t.getBottomLeft(card).dy, lessThan(top));

      // 종도 함께 스크롤되므로 홈 앱바에 연결된 실제 동작으로 시트를 연다.
      t
          .widget<ReplyAppBar>(find.byType(ReplyAppBar, skipOffstage: false))
          .onNotification!();
      await t.pumpAndSettle();
      expect(sheet, findsOneWidget);
      final before = t.widget<HomeUsageCards>(card);
      ProviderScope.containerOf(
        t.element(card),
        listen: false,
      ).invalidate(homeSummaryProvider);
      await t.pumpAndSettle();
      expect(t.widget<HomeUsageCards>(card), isNot(same(before)));
      expect(t.getBottomLeft(card).dy, lessThan(top));

      await t.tap(find.text('사용량 알림'));
      await t.tap(find.text('사용량 알림'));
      expect(repo.requests, 1);
      repo.gate!.complete();
      await t.pumpAndSettle();
      expect(repo.items.single.unread, isFalse);
      expect(sheet, findsNothing);
      expect(scroll.pixels, closeTo(target, 1));
      expect(t.getTopLeft(card).dy, closeTo(top, 1));
      expect(
        t.getBottomLeft(card).dy,
        lessThan(t.getTopLeft(find.byType(ReplyBottomNavigation)).dy),
      );
      // 두 카드 사이의 여백을 피해 왼쪽 사용량 카드의 터치 영역을 확인한다.
      expect(card.hitTestable(at: const Alignment(-0.5, 0)), findsOneWidget);
    });
  }

  testWidgets('사용량 회귀: 읽음 처리 중 홈을 떠나면 뒤늦게 이동하지 않는다', (t) async {
    final repo = _Repo([sample(0)])..gate = Completer<void>();
    await launch(
      t,
      repo,
      realApp: true,
      arrival: _ArrivalStore()..ready.complete(true),
    );
    await open(t);
    await t.tap(find.text('알림 0'));
    expect(repo.requests, 1);
    await t.pumpWidget(const SizedBox.shrink());
    repo.gate!.complete();
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    expect(sheet, findsNothing);
  });

  testWidgets('홈에서 공지 종료는 편집 콜백을 호출하고 광고 보상은 사용량 카드로 이동한다', (t) async {
    var edits = 0;
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          clockProvider.overrideWithValue(() => now),
          ...mockStoreData(),
          notificationRepositoryProvider.overrideWithValue(_Repo(everyType)),
          notificationWindowProvider.overrideWithValue(NotificationWindow(now)),
          replyRepositoryProvider.overrideWithValue(MockReplyRepository()),
        ],
        child: MaterialApp(
          theme: buildReplyTheme(),
          home: Scaffold(body: HomeScreen(onNoticeEdit: () => edits++)),
        ),
      ),
    );
    await t.pumpAndSettle();
    await open(t);
    await tap(t, find.text('공지 기간이 끝났어요'));
    expect(edits, 1);
    await open(t);
    await tap(t, find.text('AI 답글 5회를 받았어요'));
    expect(t.getTopLeft(find.byType(HomeUsageCards)).dy, closeTo(0, 1));
    expect(edits, 1);
  });

  testWidgets('전체 알림 뒤로가기로 실제 홈에 복귀하고 배지·탭·스크롤 보존', (t) async {
    final repo = _Repo([sample(0)]);
    await launch(t, repo, realApp: true);
    final nav = find.byType(ReplyBottomNavigation);
    final home = find.byType(ListView).first;
    final scroll = t
        .state<ScrollableState>(
          find.descendant(of: home, matching: find.byType(Scrollable)).first,
        )
        .position;
    final offset = scroll.pixels;
    expect(t.getSize(find.byType(NotificationBadge)), const Size.square(8));
    expect(badge, findsOneWidget);
    await open(t);
    expect(nav.hitTestable(), findsNothing);
    expect(t.getBottomLeft(sheet).dy, 844);
    await drag(t, list, -250);
    expect(scroll.pixels, offset);
    await tap(t, all);
    await tap(t, find.byTooltip('뒤로가기'));
    expect(sheet, findsNothing);
    expect(nav.hitTestable(), findsOneWidget);
    expect(t.widget<ReplyBottomNavigation>(nav).selectedTab, ReplyTab.home);
    expect(scroll.pixels, offset);
    expect(t.getSize(find.byType(NotificationBadge)), Size.zero);
    expect(badge, findsNothing);
    expect(repo.items.single.unread, isFalse);
  });

  for (final size in [const Size(390, 844), const Size(320, 568)]) {
    for (final scale in [1.0, 1.5, 2.0]) {
      testWidgets('$size 글자 $scale배 긴 목록 내부 스크롤과 상단에서 축소', (t) async {
        await launch(
          t,
          _Repo(
            List.generate(
              24,
              (i) => sample(
                i,
                at: now.subtract(Duration(days: i)),
                long: i % 5 == 0,
              ),
            ),
          ),
          size: size,
          scale: scale,
        );
        await open(t);
        expect(t.getSize(sheet).height, closeTo(size.height * 591 / 844, .1));
        await drag(t, find.text('알림'), -240);
        expect(t.getCenter(find.text('알림')).dx, closeTo(size.width / 2, .1));
        expect(
          t.getTopLeft(find.byTooltip('뒤로가기')).dy,
          greaterThanOrEqualTo(47),
        );
        expect(
          t.getTopRight(find.text('알림')).dx,
          lessThan(t.getTopLeft(all).dx),
        );
        final header = t.getTopLeft(find.text('알림'));
        final scrollable = find.descendant(
          of: list,
          matching: find.byType(Scrollable),
        );
        final last = find.text('알림 23');
        await t.scrollUntilVisible(
          last,
          350,
          scrollable: scrollable,
          maxScrolls: 80,
        );
        await t.pumpAndSettle();
        expect(last.hitTestable(), findsOneWidget);
        expect(t.getTopLeft(find.text('알림')), header);
        final pos = t.state<ScrollableState>(scrollable).position;
        pos.jumpTo(pos.maxScrollExtent);
        await t.pumpAndSettle();
        expect(
          t.getBottomLeft(find.byKey(const ValueKey('sample-23'))).dy,
          lessThanOrEqualTo(size.height - 34 + .1),
        );
        await drag(t, list, 80);
        expect(t.getTopLeft(sheet).dy, closeTo(0, .1));
        pos.jumpTo(0);
        await t.pumpAndSettle();
        await drag(t, list, 215);
        expect(t.getSize(sheet).height, closeTo(size.height * 591 / 844, .1));
        expect(t.takeException(), isNull);
      });
    }
  }
}
