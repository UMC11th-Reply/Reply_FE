import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reply/app/reply_app.dart';
import 'package:reply/data/repositories/mock_reply_repository.dart';
import 'package:reply/ui/core/reply_navigation.dart';
import 'package:reply/ui/core/reply_rows.dart';
import 'package:reply/ui/history/reply_detail_screen.dart';
import 'package:reply/ui/history/reply_history_screen.dart';
import 'package:reply/ui/history/reply_history_view_model.dart';
import 'package:reply/ui/home/home_screen.dart';
import 'package:reply/ui/home/widgets/recent_replies_section.dart';
import 'package:reply/ui/my/my_screen.dart';

import 'core/widget_support.dart';

import '../mock_repositories.dart';

final tabs = find.byType(ReplyBottomNavigation);

Future<void> openApp(
  WidgetTester tester, {
  required bool compact,
  required MockReplyRepository repository,
}) async {
  final top = compact ? 24.0 : 47.0;
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = compact
      ? const Size(320, 568)
      : const Size(390, 844);
  tester.view.padding = FakeViewPadding(top: top, bottom: 34);
  tester.platformDispatcher.textScaleFactorTestValue = compact ? 2 : 1;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        replyRepositoryProvider.overrideWithValue(repository),
        ...mockStoreData(),
      ],
      child: const ReplyApp(initialLocation: '/'),
    ),
  );
  await tester.pumpAndSettle();
  expect(
    tester.getTopLeft(find.byType(ReplyAppBar)).dy,
    greaterThanOrEqualTo(top),
  );
}

void expectTab(WidgetTester tester, ReplyTab selected) {
  expect(tabs, findsOneWidget);
  expect(find.byType(NavigationBar), findsNothing);
  expect(tester.widget<ReplyBottomNavigation>(tabs).selectedTab, selected);
  expect(
    tester.getBottomRight(tabs).dy,
    lessThanOrEqualTo(tester.view.physicalSize.height - 34),
  );
}

/// 홈의 공지에도 [전체보기]가 있어 최근 만든 답글의 것만 찾는다.
final _allReplies = find.descendant(
  of: find.byType(RecentRepliesSection),
  matching: find.text('전체보기'),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadFont);

  for (final empty in [true, false]) {
    testWidgets(
      '320×568 글자 2배에서 ${empty ? "키보드 사용법 버튼" : "마지막 답글"}이 하단 탭 위에 보인다',
      (tester) async {
        final repo = MockReplyRepository(records: empty ? [] : null);
        await openApp(tester, compact: true, repository: repo);
        expectTab(tester, ReplyTab.home);
        final before = tester.getRect(tabs);
        final last = empty
            ? find.text('키보드 사용법 보기')
            : find.text(repo.records[2].reply);
        await tester.scrollUntilVisible(last, 120);
        await tester.drag(find.byType(ListView), const Offset(0, -300));
        await tester.pumpAndSettle();
        if (empty) {
          expect(find.text('아직 만든 답글이 없어요'), findsOneWidget);
          expect(_allReplies, findsNothing);
        }
        expect(tester.getRect(tabs), before);
        expect(tester.getBottomRight(last).dy, lessThanOrEqualTo(before.top));
        expect(last.hitTestable(), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('홈·마이 내용이 하단 탭 뒤로 이어지고 마지막 내용은 가리지 않는다', (tester) async {
    await openApp(tester, compact: false, repository: MockReplyRepository());
    final list = find.byType(ListView);
    expect(tester.getBottomRight(list).dy, 844);
    await tester.tap(find.descendant(of: tabs, matching: find.text('마이')));
    await tester.pumpAndSettle();
    expect(tester.getBottomRight(list).dy, 844);
    await tester.drag(list, const Offset(0, -600));
    await tester.pumpAndSettle();
    final logout = find.text('로그아웃');
    expect(
      tester.getBottomRight(logout).dy,
      lessThan(tester.getTopLeft(tabs).dy),
    );
    expect(logout.hitTestable(), findsOneWidget);
    await tester.tap(find.descendant(of: tabs, matching: find.text('홈')));
    await tester.pumpAndSettle();
  });

  for (final compact in [false, true]) {
    testWidgets(
      '${compact ? "320×568 글자 2배" : "390×844"}에서 히스토리와 상세 복귀 시 탭 선택과 홈 스크롤을 유지한다',
      (tester) async {
        await openApp(
          tester,
          compact: compact,
          repository: MockReplyRepository(),
        );
        Future<void> tap(Finder target) async {
          await tester.tap(target.hitTestable());
          await tester.pumpAndSettle();
        }

        expectTab(tester, ReplyTab.home);
        final all = _allReplies;
        await tester.scrollUntilVisible(all, 180);
        await tester.pumpAndSettle();
        final position = tester.getTopLeft(all).dy;
        await tap(all);
        expect(find.byType(ReplyHistoryScreen), findsOneWidget);
        expect(tabs, findsNothing);
        final first = find.byType(ReplyHistoryRow).first;
        await tester.scrollUntilVisible(
          first,
          150,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        await tap(first);
        expect(find.byType(ReplyDetailScreen), findsOneWidget);
        expect(tabs, findsNothing);
        await tap(find.byTooltip('뒤로가기'));
        expect(find.byType(ReplyHistoryScreen), findsOneWidget);
        expect(tabs, findsNothing);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(find.byType(HomeScreen), findsOneWidget);
        expectTab(tester, ReplyTab.home);
        expect(tester.getTopLeft(all).dy, closeTo(position, 1));

        await tap(find.descendant(of: tabs, matching: find.text('마이')));
        expectTab(tester, ReplyTab.my);
        expect(find.byType(MyScreen), findsOneWidget);
        final history = find.text('답글 내역');
        await tester.scrollUntilVisible(history, 160);
        await tester.pumpAndSettle();
        await tap(history);
        await tester.pumpAndSettle();
        expect(find.byType(ReplyHistoryScreen), findsOneWidget);
        expect(tabs, findsNothing);
        await tap(find.byTooltip('뒤로가기'));
        expectTab(tester, ReplyTab.my);
        await tap(find.descendant(of: tabs, matching: find.text('홈')));
        expectTab(tester, ReplyTab.home);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
