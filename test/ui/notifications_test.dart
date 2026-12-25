import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reply/app/reply_app.dart';
import 'package:reply/data/repositories/notification_repository.dart';
import 'package:reply/domain/models/app_notification.dart';
import 'package:reply/ui/core/reply_buttons.dart';
import 'package:reply/ui/core/reply_navigation.dart';
import 'package:reply/ui/core/reply_theme.dart';
import 'package:reply/ui/core/reply_tokens.dart';
import 'package:reply/ui/home/view_models/notification_view_model.dart';
import 'package:reply/ui/home/widgets/notification_item.dart';
import 'package:reply/ui/home/widgets/notification_sheet.dart';

import 'core/widget_support.dart';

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

Future<void> launch(
  WidgetTester t,
  NotificationRepository repo, {
  Size size = const Size(390, 844),
  double scale = 1,
  ValueChanged<DateTime>? report,
  VoidCallback? usage,
  VoidCallback? notice,
  bool realApp = false,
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
        notificationRepositoryProvider.overrideWithValue(repo),
        notificationWindowProvider.overrideWithValue(NotificationWindow(now)),
      ],
      child: realApp
          ? const ReplyApp()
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

  test('KST 자정부터 오늘, 어제부터 7일 전까지 이전 7일, 8일 전부터 오래된 알림', () {
    final window = NotificationWindow(now);
    final midnight = DateTime.utc(2026, 12, 24, 15);
    const tick = Duration(microseconds: 1);
    NotificationGroup? group(DateTime at) => window.groupOf(sample(0, at: at));
    expect(group(now), NotificationGroup.today);
    expect(group(midnight), NotificationGroup.today);
    expect(group(midnight.subtract(tick)), NotificationGroup.previousWeek);
    final week = midnight.subtract(const Duration(days: 7));
    expect(group(week), NotificationGroup.previousWeek);
    expect(group(week.subtract(tick)), NotificationGroup.older);
    expect(
      group(midnight.subtract(const Duration(days: 8))),
      NotificationGroup.older,
    );
    expect(group(now.add(tick)), isNull);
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
      expect(window.isVisibleUnread(included), isTrue);
      expect(window.groupOf(expired), isNull, reason: today.toString());
      expect(window.isVisibleUnread(expired), isFalse);
    }
  });

  testWidgets('오래된 알림만 있어도 한 그룹에서 최신순으로 표시하고 개별 읽음 후 이동한다', (t) async {
    final repo = _Repo([
      sample(30, at: DateTime.utc(2026, 11, 24, 15)),
      sample(8, at: now.subtract(const Duration(days: 8))),
    ]);
    var visits = 0;
    await launch(t, repo, usage: () => visits++);
    expect(badge, findsOneWidget);
    await open(t);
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
    expect(badge, findsOneWidget);
  });

  testWidgets('오래된 알림에만 미읽음이 있으면 배지를 표시하고 한 달 이내만 모두 읽는다', (t) async {
    final expired = sample(31, at: DateTime.utc(2026, 11, 24, 14, 59, 59));
    final repo = _Repo([
      expired,
      sample(30, at: DateTime.utc(2026, 11, 24, 15)),
      sample(0).markRead(now),
      sample(8, at: now.subtract(const Duration(days: 8))),
    ]);
    await launch(t, repo);
    expect(badge, findsOneWidget);
    await open(t);
    expect(find.text('오늘'), findsOneWidget);
    expect(find.text('이전 7일'), findsNothing);
    expect(find.text('오래된 알림'), findsOneWidget);
    expect(find.text('알림 31'), findsNothing);
    expect(t.widget<ReplyButton>(all).onPressed, isNotNull);
    await tap(t, all);
    expect(t.widget<ReplyButton>(all).onPressed, isNull);
    await t.tapAt(const Offset(10, 120));
    await t.pumpAndSettle();
    expect(badge, findsNothing);
    final stored = await repo.fetch();
    expect(stored, hasLength(4));
    expect(stored.where((item) => item.unread), [expired]);
    expect(stored[2].readAt, now);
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
      expect(t.widget<ReplyButton>(all).onPressed == null, count == 0);
      if (count == 0) expect(find.text('아직 받은 알림이 없어요'), findsOneWidget);
      await drag(t, find.text('알림'), -160);
      expect(t.getTopLeft(sheet).dy, closeTo(47, .1));
      expect(t.getTopLeft(find.text('알림')).dy, lessThan(120));
      await drag(t, list, 230);
      expect(t.getSize(sheet).height, closeTo(591, .1));
      await drag(t, list, -180);
      expect(t.getTopLeft(sheet).dy, closeTo(47, .1));
      await drag(t, find.text('알림'), 190);
      expect(t.getSize(sheet).height, closeTo(591, .1));
      await drag(t, list, 115);
      expect(sheet, findsNothing);
    });
  }

  testWidgets('미완료 드래그는 가까운 높이로 복귀하고 핸들로 닫힌다', (t) async {
    await launch(t, MockNotificationRepository([]));
    await open(t);
    final g = await t.startGesture(t.getTopLeft(sheet) + const Offset(195, 12));
    await g.moveBy(const Offset(0, -30));
    await g.moveBy(const Offset(0, -45));
    await t.pump(const Duration(milliseconds: 300));
    expect(t.getSize(sheet).height, inExclusiveRange(591, 797));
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
    expect(t.getTopLeft(sheet).dy, closeTo(47, .1));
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

  testWidgets('혼합 읽음 상태, 리포트 연월 전달, 재진입 및 전체 읽음', (t) async {
    final months = <DateTime>[];
    final repo = MockNotificationRepository.sample(now);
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
      await tap(t, find.byKey(ValueKey(id)));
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

  testWidgets('실제 홈의 배지와 GNB 위 모달, 닫은 뒤 탭·스크롤 보존', (t) async {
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
    await drag(t, find.text('알림'), 250);
    await t.tapAt(const Offset(10, 120));
    await t.pumpAndSettle();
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
        expect(t.getTopLeft(sheet).dy, closeTo(47, .1));
        pos.jumpTo(0);
        await t.pumpAndSettle();
        await drag(t, list, 215);
        expect(t.getSize(sheet).height, closeTo(size.height * 591 / 844, .1));
        expect(t.takeException(), isNull);
      });
    }
  }
}
