import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reply/app/reply_app.dart';
import 'package:reply/data/repositories/mock_reply_repository.dart';
import 'package:reply/data/repositories/sample_replies_provider.dart';
import 'package:reply/data/services/report_arrival_store.dart';
import 'package:reply/domain/models/monthly_report.dart';
import 'package:reply/ui/core/reply_feedback.dart';
import 'package:reply/ui/history/reply_history_screen.dart';
import 'package:reply/ui/history/reply_history_view_model.dart';
import 'package:reply/ui/home/home_screen.dart';
import 'package:reply/ui/home/widgets/recent_replies_section.dart';
import 'package:reply/ui/report/view_models/report_view_model.dart';
import 'package:reply/ui/report/views/monthly_report_screen.dart';

import '../../mock_repositories.dart';
import '../core/widget_support.dart';

const november = YearMonth(2026, 11);
const december = YearMonth(2026, 12);

/// 12월 리포트가 발행되는 순간. 한국 시간 2027년 1월 1일 0시다.
final published = DateTime.utc(2026, 12, 31, 15);

class _MemoryStore implements ReportArrivalStore {
  final shown = <YearMonth>{};
  @override
  Future<bool> wasShown(ReportArrivalScope scope, YearMonth month) async =>
      shown.contains(month);
  @override
  Future<void> markShown(ReportArrivalScope scope, YearMonth month) async =>
      shown.add(month);
}

/// 앱과 ProviderContainer를 하나로 유지한 채 시간만 옮긴다.
class _Session {
  _Session(this.t, this.now, {List<YearMonth> shown = const [november]}) {
    container = ProviderContainer(
      overrides: [
        ...mockStoreData(),
        clockProvider.overrideWithValue(() => now),
        replyRepositoryProvider.overrideWithValue(MockReplyRepository()),
        reportArrivalStoreProvider.overrideWithValue(
          _MemoryStore()..shown.addAll(shown),
        ),
      ],
    );
  }

  final WidgetTester t;
  DateTime now;
  late final ProviderContainer container;

  Future<void> open() async {
    // 라우터가 앱 전체에서 하나라 앞 테스트의 화면을 먼저 비운다.
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const ReplyApp(initialLocation: '/'),
      ),
    );
    await t.pumpAndSettle();
  }

  /// 앱을 켜 둔 채 시간이 흐른다.
  Future<void> elapse(Duration duration) async {
    now = now.add(duration);
    await t.pump(duration);
    await t.pumpAndSettle();
  }

  /// 백그라운드에서는 타이머가 멈추므로 복귀한 뒤에만 시간을 알 수 있다.
  Future<void> background(Duration duration) async {
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      t.binding.handleAppLifecycleStateChanged(state);
    }
    now = now.add(duration);
    for (final state in [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      t.binding.handleAppLifecycleStateChanged(state);
    }
    await t.pumpAndSettle();
  }

  Future<void> tap(Finder target) async {
    await t.ensureVisible(target);
    await t.pumpAndSettle();
    await t.tap(target.hitTestable());
    await t.pumpAndSettle();
  }

  Future<void> back() async {
    await t.tap(find.byTooltip('뒤로가기'));
    await t.pumpAndSettle();
  }

  /// 다음 테스트를 위해 홈으로 돌아온 뒤 타이머까지 정리한다.
  Future<void> close() async {
    expect(find.byType(HomeScreen), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    container.dispose();
  }
}

final banner = find.descendant(
  of: find.byType(HomeScreen),
  matching: find.text('12월 리포트가 도착했어요'),
);

/// 홈의 공지에도 [전체보기]가 있어 최근 만든 답글의 것만 찾는다.
final _allReplies = find.descendant(
  of: find.byType(RecentRepliesSection),
  matching: find.text('전체보기'),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadFont);

  const hour = Duration(hours: 1);
  final expiry = published.add(reportBannerPeriod);

  for (final background in [false, true]) {
    final how = background ? '백그라운드 복귀' : '앱을 켜 둔 상태';

    testWidgets('$how: 7일이 지난 배너를 숨긴다', (t) async {
      final app = _Session(
        t,
        expiry.subtract(hour),
        shown: [november, december],
      );
      await app.open();
      expect(banner, findsOneWidget);
      const second = Duration(seconds: 1);
      final pass = background ? app.background : app.elapse;
      await pass(hour - second);
      expect(banner, findsOneWidget);
      await pass(second);
      expect(banner, findsNothing);
      expect(find.byType(ReplyDialog), findsNothing);
      await app.close();
    });

    testWidgets('$how: 새 달의 팝업, 배너, 상세 목록이 함께 바뀐다', (t) async {
      final app = _Session(t, published.subtract(hour));
      await app.open();
      expect(find.byType(ReplyDialog), findsNothing);
      expect(banner, findsNothing);
      Future<List<YearMonth>> months() async => [
        for (final report in await app.container.read(
          publishedReportsProvider.future,
        ))
          report.month,
      ];
      expect((await months()).first, november);

      await (background ? app.background : app.elapse)(hour);
      expect((await months()).first, december);
      expect(find.byType(ReplyDialog), findsOneWidget);
      await app.tap(find.text('리포트 보기'));
      expect(find.byType(MonthlyReportScreen), findsOneWidget);
      expect(find.text('2026년 12월'), findsOneWidget);
      expect(find.textContaining('볼 수 있는 기간이 지났거나'), findsNothing);
      await app.tap(find.byTooltip('이전 달'));
      expect(find.text('2026년 11월'), findsOneWidget);
      await app.back();
      expect(banner, findsOneWidget);
      expect(find.byType(ReplyDialog), findsNothing);
      await app.close();
    });

    testWidgets('$how: 다른 화면에서 건너뛴 팝업을 홈에 돌아올 때 띄운다', (t) async {
      final app = _Session(t, published.subtract(hour));
      await app.open();
      await t.scrollUntilVisible(_allReplies, 250);
      await app.tap(_allReplies);
      expect(find.byType(ReplyHistoryScreen), findsOneWidget);
      await (background ? app.background : app.elapse)(hour);
      expect(find.byType(ReplyDialog), findsNothing);
      await app.back();
      expect(find.byType(ReplyHistoryScreen), findsNothing);
      expect(find.byType(ReplyDialog), findsOneWidget);
      await app.tap(find.text('다음에 볼게요'));
      await app.close();
    });

    testWidgets('$how: 마이에서 연 최신 리포트도 새 달로 바뀐다', (t) async {
      final app = _Session(t, published.subtract(hour));
      await app.open();
      await app.tap(find.text('마이'));
      await t.scrollUntilVisible(find.text('월별 리포트'), 160);
      await app.tap(find.text('월별 리포트'));
      expect(find.text('2026년 11월'), findsOneWidget);
      await (background ? app.background : app.elapse)(hour);
      expect(find.text('2026년 12월'), findsOneWidget);
      await app.back();
      await app.tap(find.text('홈'));
      expect(find.byType(ReplyDialog), findsOneWidget);
      await app.tap(find.text('다음에 볼게요'));
      await app.close();
    });
  }

  testWidgets('달이 그대로면 복귀해도 목록을 다시 조회하거나 화면을 초기화하지 않는다', (t) async {
    final app = _Session(t, published.subtract(const Duration(days: 5)));
    await app.open();
    await app.tap(find.text('마이'));
    await t.scrollUntilVisible(find.text('월별 리포트'), 160);
    await app.tap(find.text('월별 리포트'));
    await app.tap(find.byTooltip('이전 달'));
    var updates = 0;
    app.container.listen(publishedReportsProvider, (_, _) => updates++);
    await app.background(hour);
    expect(updates, 0);
    expect(find.text('2026년 10월'), findsOneWidget);
    await app.back();
    await app.tap(find.text('홈'));
    await app.close();
  });
}
