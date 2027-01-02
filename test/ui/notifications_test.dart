import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reply/app/reply_app.dart';
import 'package:reply/data/repositories/mock_reply_repository.dart';
import 'package:reply/data/repositories/notification_repository.dart';
import 'package:reply/data/repositories/sample_replies_provider.dart';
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

import 'core/widget_support.dart';

import '../mock_repositories.dart';

final now = DateTime.utc(2026, 12, 25, 3);
final sheet = find.byType(DraggableScrollableSheet);
final list = find.descendant(
  of: sheet,
  matching: find.byType(CustomScrollView),
);
final badge = find.bySemanticsLabel('읽지 않은 알림 있음');
final all = find.widgetWithText(ReplyButton, '모두 읽음');

AppNotification sample(int i, {DateTime? at, bool long = false}) =>
    AppNotification(
      id: 'sample-$i',
      title: '알림 $i',
      type: NotificationType.adReward,
      description: long ? '한글로 작성한 긴 합성 알림 예시입니다. ' * 5 : '알림 내용',
      occurredAt: at ?? now.subtract(Duration(minutes: i)),
    );

class _Repo extends MockNotificationRepository {
  _Repo(super.items);
  Completer<void>? loading;
  bool failFetch = false;
  bool failRead = false;
  int requests = 0;
  Completer<void>? gate;

  @override
  Future<List<AppNotification>> fetch() async {
    await loading?.future;
    if (failFetch) throw StateError('조회 실패');
    return super.fetch();
  }

  Future<void> save() async {
    requests++;
    await gate?.future;
    if (failRead) throw StateError('읽기 실패');
  }

  @override
  Future<DateTime> markRead(String id) async {
    await save();
    return super.markRead(id);
  }

  @override
  Future<DateTime> markAllRead(Set<String> ids) async {
    await save();
    return super.markAllRead(ids);
  }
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
  ValueChanged<DateTime>? report,
  VoidCallback? usage,
  VoidCallback? notice,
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
Future<void> drag(WidgetTester t, Finder target, double y) async {
  await t.timedDrag(target, Offset(0, y), const Duration(milliseconds: 450));
  await t.pumpAndSettle();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadFont);

  test('KST 12월 25일에는 19일 00시부터 현재까지가 최근 7일이다', () {
    final window = NotificationWindow(now);
    final midnight = DateTime.utc(2026, 12, 24, 15);
    final first = DateTime.utc(2026, 12, 18, 15);
    const tick = Duration(microseconds: 1);
    for (final (at, group, eligible) in [
      (now.add(tick), null, false),
      (now, NotificationGroup.today, true),
      (midnight, NotificationGroup.today, true),
      (midnight.subtract(tick), NotificationGroup.previousWeek, true),
      (first, NotificationGroup.previousWeek, true),
      (first.subtract(tick), NotificationGroup.older, false),
      (now.subtract(const Duration(days: 7)), NotificationGroup.older, false),
      (now.subtract(const Duration(days: 8)), NotificationGroup.older, false),
    ]) {
      final item = sample(0, at: at);
      expect(window.groupOf(item), group, reason: at.toString());
      expect(window.isRecentUnread(item), eligible, reason: at.toString());
      expect(window.isRecentUnread(item.markRead(now)), isFalse);
    }
  });

  test('KST 자정에 6일 전 알림은 오래된 알림으로 넘어가고 미읽음은 유지된다', () {
    final item = sample(6, at: DateTime.utc(2026, 12, 18, 15));
    final midnight = DateTime.utc(2026, 12, 25, 15);
    final before = NotificationWindow(
      midnight.subtract(const Duration(microseconds: 1)),
    );
    final after = NotificationWindow(midnight);
    expect(before.groupOf(item), NotificationGroup.previousWeek);
    expect(before.isRecentUnread(item), isTrue);
    expect(after.groupOf(item), NotificationGroup.older);
    expect(after.isRecentUnread(item), isFalse);
    expect(item.unread, isTrue);
  });

  test('한 달 전 KST 자정은 포함하고 직전 시각은 제외한다. 월말·윤년·연도 변경도 적용한다', () {
    for (final (today, firstDay) in [
      (DateTime.utc(2026, 12, 25), DateTime.utc(2026, 11, 25)),
      (DateTime.utc(2026, 3, 31), DateTime.utc(2026, 2, 28)),
      (DateTime.utc(2024, 3, 31), DateTime.utc(2024, 2, 29)),
      (DateTime.utc(2024, 2, 29), DateTime.utc(2024, 1, 29)),
      (DateTime.utc(2026, 5, 31), DateTime.utc(2026, 4, 30)),
      (DateTime.utc(2027, 1, 1), DateTime.utc(2026, 12, 1)),
    ]) {
      final window = NotificationWindow(today);
      final start = firstDay.subtract(const Duration(hours: 9));
      final included = sample(1, at: start);
      final expired = sample(
        2,
        at: start.subtract(const Duration(microseconds: 1)),
      );
      expect(
        window.groupOf(included),
        NotificationGroup.older,
        reason: today.toString(),
      );
      expect(window.isRecentUnread(included), isFalse);
      expect(window.groupOf(expired), isNull, reason: today.toString());
      expect(window.isRecentUnread(expired), isFalse);
    }
  });

  testWidgets('오래된 알림만 있어도 한 그룹에서 최신순으로 표시하고 개별 읽음 후 이동한다', (t) async {
    final repo = _Repo([
      sample(30, at: DateTime.utc(2026, 11, 24, 15)),
      sample(8, at: now.subtract(const Duration(days: 8))),
    ]);
    var visits = 0;
    await launch(t, repo, usage: () => visits++);
    expect(badge, findsNothing);
    await open(t);
    expect(t.widget<ReplyButton>(all).onPressed, isNull);
    expect(find.text('오늘'), findsNothing);
    expect(find.text('이전 7일'), findsNothing);
    expect(find.text('오래된 알림'), findsOneWidget);
    expect(find.text('아직 받은 알림이 없어요'), findsNothing);
    expect(
      t.getTopLeft(find.text('알림 8')).dy,
      lessThan(t.getTopLeft(find.text('알림 30')).dy),
    );
    await tap(t, find.text('알림 8'));
    expect(visits, 1);
    final stored = await repo.fetch();
    expect(stored.last.unread, isFalse);
    expect(stored.first.unread, isTrue);
    expect(badge, findsNothing);
  });

  testWidgets('오래된 알림에만 미읽음이 있으면 배지가 없고 모두 읽음이 비활성화된다', (t) async {
    final old = sample(7, at: now.subtract(const Duration(days: 7)));
    final repo = _Repo([sample(0).markRead(now), old]);
    await launch(t, repo);
    expect(badge, findsNothing);
    await open(t);
    expect(find.text('오늘'), findsOneWidget);
    expect(find.text('이전 7일'), findsNothing);
    expect(find.text('오래된 알림'), findsOneWidget);
    expect(find.text('알림 7'), findsOneWidget);
    expect(t.widget<ReplyButton>(all).onPressed, isNull);
    await tap(t, all);
    expect(repo.requests, 0);
    expect((await repo.fetch()).last.unread, isTrue);
  });

  testWidgets('모두 읽음은 오늘과 6일 전 자정까지 적용하고 그 직전 알림은 개별 읽음만 가능하다', (t) async {
    final first = DateTime.utc(2026, 12, 18, 15);
    final old = sample(7, at: first.subtract(const Duration(microseconds: 1)));
    final month = sample(30, at: DateTime.utc(2026, 11, 24, 15));
    final expired = sample(31, at: DateTime.utc(2026, 11, 24, 14, 59, 59));
    final repo = _Repo([
      sample(0),
      sample(6, at: first),
      old,
      month,
      expired,
      sample(1).markRead(now),
    ]);
    var visits = 0;
    await launch(t, repo, usage: () => visits++);
    expect(badge, findsOneWidget);
    await open(t);
    await drag(t, find.text('알림'), -230);
    expect(find.text('이전 7일'), findsOneWidget);
    expect(find.text('오래된 알림'), findsOneWidget);
    expect(
      t.getTopLeft(find.text('알림 6')).dy,
      lessThan(t.getTopLeft(find.text('오래된 알림')).dy),
    );
    expect(
      t.getTopLeft(find.text('알림 7')).dy,
      greaterThan(t.getTopLeft(find.text('오래된 알림')).dy),
    );
    expect(find.text('알림 31'), findsNothing);
    expect(t.widget<ReplyButton>(all).onPressed, isNotNull);
    await tap(t, all);
    expect(t.widget<ReplyButton>(all).onPressed, isNull);
    final stored = await repo.fetch();
    expect(stored, hasLength(6));
    expect(stored.where((item) => item.unread), [old, month, expired]);
    expect(stored.last.readAt, now);
    await drag(t, find.text('알림'), 240);
    await t.tapAt(const Offset(10, 120));
    await t.pumpAndSettle();
    expect(badge, findsNothing);
    await open(t);
    expect(t.widget<ReplyButton>(all).onPressed, isNull);
    await drag(t, find.text('알림'), -230);
    await tap(t, find.text('알림 7'));
    expect(visits, 1);
    expect((await repo.fetch()).where((item) => item.unread), [month, expired]);
  });

  testWidgets('표시 기간이 지난 알림만 있으면 빈 화면이고 저장된 알림은 유지한다', (t) async {
    final expired = sample(1, at: DateTime.utc(2026, 11, 24, 14, 59, 59));
    final repo = _Repo([expired]);
    await launch(t, repo);
    expect(badge, findsNothing);
    await open(t);
    for (final label in ['오늘', '이전 7일', '오래된 알림']) {
      expect(find.text(label), findsNothing);
    }
    expect(find.text('아직 받은 알림이 없어요'), findsOneWidget);
    expect(t.widget<ReplyButton>(all).onPressed, isNull);
    expect(await repo.fetch(), [expired]);
  });

  for (final count in [0, 1, 4, 24]) {
    testWidgets('$count건 기본 높이, 핸들 스냅, 목록 축소, 아래로 닫기', (t) async {
      await launch(
        t,
        MockNotificationRepository(List.generate(count, (i) => sample(i))),
      );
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
    await launch(
      t,
      MockNotificationRepository(List.generate(24, (i) => sample(i))),
    );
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
    await launch(t, MockNotificationRepository([]));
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
    expect((await repo.fetch()).single.unread, isFalse);
  });

  testWidgets('목록 아래에서 실패한 읽음 안내가 보이고 같은 항목을 재시도한다', (t) async {
    final repo = _Repo(List.generate(24, (i) => sample(i)))..failRead = true;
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
    expect((await repo.fetch()).last.unread, isTrue);
    repo.failRead = false;
    await t.ensureVisible(last);
    await t.pumpAndSettle();
    await tap(t, last);
    expect((await repo.fetch()).last.unread, isFalse);
  });

  for (final compact in [false, true]) {
    testWidgets('알림 7종의 제목·설명·아이콘과 모두 읽음 (작은 화면 및 2배 확대: $compact)', (t) async {
      const icons = {
        NotificationType.monthlyReport: 'report',
        NotificationType.adReward: 'refill',
        NotificationType.monthlyRefill: 'refill',
        NotificationType.noticeExpired: 'megaphone',
        NotificationType.creditLow: 'refill',
        NotificationType.creditExhausted: 'refill',
        NotificationType.serviceNotice: 'megaphone',
      };
      final repo = MockNotificationRepository.sample(now);
      final items = [...await repo.fetch()]
        ..sort((a, b) => b.occurredAt.compareTo(a.occurredAt));
      expect(
        items.map((e) => e.type),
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
      for (final item in items) {
        final row = find.byKey(ValueKey(item.id));
        await t.scrollUntilVisible(row, 160, scrollable: scrollable);
        await t.pumpAndSettle();
        expect(
          find.descendant(of: row, matching: find.text(item.title)),
          findsOneWidget,
        );
        expect(
          find.descendant(of: row, matching: find.text(item.description)),
          findsOneWidget,
        );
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
      expect((await repo.fetch()).every((e) => !e.unread), isTrue);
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
      final item = (await MockNotificationRepository.sample(
        now,
      ).fetch()).singleWhere((e) => e.type == type);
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
        expect((await repo.fetch()).single.unread, isFalse);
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
    final months = <DateTime>[];
    final records = await MockNotificationRepository.sample(now).fetch();
    final repo = MockNotificationRepository(
      records
          .where(
            (item) =>
                item.type == NotificationType.monthlyReport ||
                item.type == NotificationType.adReward ||
                !item.unread,
          )
          .toList(),
    );
    await launch(t, repo, report: months.add);
    expect(t.getSize(find.byType(NotificationBadge)), const Size.square(8));
    await open(t);
    expect(find.text('오늘'), findsOneWidget);
    expect(find.text('이전 7일'), findsOneWidget);
    expect(find.text('오래된 알림'), findsOneWidget);
    expect(find.text('2시간 전'), findsOneWidget);
    Finder unread() => find.descendant(
      of: find.byType(NotificationItem),
      matching: find.byWidgetPredicate(
        (w) => w is Material && w.color == ReplyColors.main50,
      ),
    );
    expect(unread(), findsNWidgets(2));
    await tap(t, find.byKey(const ValueKey('report')));
    expect(months, [DateTime(2026, 11)]);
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
    expect((await repo.fetch()).every((e) => !e.unread), isTrue);
  });

  testWidgets('읽은 항목도 대상별로 이동하고 중복 읽음은 전송하지 않는다', (t) async {
    final repo = _Repo(await MockNotificationRepository.sample(now).fetch());
    final visits = <String>[];
    await launch(
      t,
      repo,
      usage: () => visits.add('usage'),
      notice: () => visits.add('notice'),
    );
    for (final id in ['reward', 'notice', 'refill']) {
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
    expect(visits, ['usage', 'notice', 'usage']);
    expect(repo.requests, 1);
  });

  testWidgets('조회 실패·재시도, 단건 및 일괄 실패 시 원상 유지, 대상 부재 안내', (t) async {
    final repo = _Repo([sample(1), sample(0)])..failFetch = true;
    await launch(t, repo);
    await open(t);
    expect(find.text('알림을 불러오지 못했어요.'), findsOneWidget);
    repo.failFetch = false;
    await tap(t, find.text('다시 시도'));
    expect(
      t.getTopLeft(find.text('알림 0')).dy,
      lessThan(t.getTopLeft(find.text('알림 1')).dy),
    );
    repo.failRead = true;
    for (final target in [all, find.text('알림 0')]) {
      await tap(t, target);
      expect(find.textContaining('읽음 처리에 실패'), findsOneWidget);
      expect((await repo.fetch()).every((e) => e.unread), isTrue);
      expect(t.widget<ReplyButton>(all).onPressed, isNotNull);
    }
    repo.failRead = false;
    await tap(t, find.text('알림 0'));
    expect(find.text('이동할 화면이 없어요.'), findsOneWidget);
    expect((await repo.fetch()).where((e) => e.unread).length, 1);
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
          reportMonth: DateTime(2026, 10),
        ),
      ])..gate = Completer<void>();
      await launch(t, repo, realApp: true, arrival: store);
      if (!delayed) {
        expect(find.byType(ReplyDialog), findsOneWidget);
        expect(find.byTooltip('알림').hitTestable(), findsNothing);
        await tap(t, find.text('다음에 볼게요'));
      }
      expect((await repo.fetch()).single.unread, isTrue);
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
      expect((await repo.fetch()).single.unread, isFalse);
      expect(
        store.shown,
        delayed ? isEmpty : equals([const YearMonth(2026, 11)]),
      );
      expect(sheet, findsNothing);
      final screen = find.byType(MonthlyReportScreen);
      expect(
        t.widget<MonthlyReportScreen>(screen).initialMonth,
        const YearMonth(2026, 10),
      );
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
      expect((await repo.fetch()).single.unread, isFalse);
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
          notificationRepositoryProvider.overrideWithValue(
            MockNotificationRepository.sample(now),
          ),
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
    final hidden = sample(1, at: DateTime.utc(2026, 11, 24, 14, 59, 59));
    final repo = _Repo([sample(0), hidden]);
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
    expect((await repo.fetch()).last.unread, isTrue);
  });

  for (final size in [const Size(390, 844), const Size(320, 568)]) {
    for (final scale in [1.0, 1.5, 2.0]) {
      testWidgets('$size 글자 $scale배 긴 목록 내부 스크롤과 상단에서 축소', (t) async {
        await launch(
          t,
          MockNotificationRepository(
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
