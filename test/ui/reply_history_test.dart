import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reply/app/reply_app.dart';
import 'package:reply/data/clock.dart';
import 'package:reply/data/repositories/mock_reply_repository.dart';
import 'package:reply/domain/models/monthly_report.dart';
import 'package:reply/domain/models/reply_record.dart';
import 'package:reply/ui/core/reply_buttons.dart';
import 'package:reply/ui/core/reply_icon.dart';
import 'package:reply/ui/core/reply_rows.dart';
import 'package:reply/ui/core/reply_theme.dart';
import 'package:reply/ui/history/reply_detail_screen.dart';
import 'package:reply/ui/history/reply_history_screen.dart';
import 'package:reply/ui/history/reply_history_view_model.dart';
import 'package:reply/ui/history/widgets/reply_history_widgets.dart';
import 'package:reply/ui/home/home_screen.dart';
import 'package:reply/ui/home/home_view_model.dart';
import 'package:reply/ui/home/widgets/recent_replies_section.dart';
import 'package:reply/ui/my/my_screen.dart';
import 'package:reply/ui/report/view_models/report_view_model.dart';

import 'core/widget_support.dart';

class _FailingRepository extends MockReplyRepository {
  final first = Completer<ReplyPage>();
  int calls = 0;
  @override
  Future<ReplyPage> fetchReplies({
    ReplyQuery query = const ReplyQuery(),
    int size = 20,
    String? cursor,
  }) {
    if (++calls == 1) return first.future;
    return super.fetchReplies(query: query, size: size, cursor: cursor);
  }

  @override
  Future<void> deleteReply(String id) async => throw StateError('삭제 실패');
  @override
  Future<void> deleteAllReplies({ReplyPeriod? period}) async =>
      throw StateError('삭제 실패');
}

/// 답글 45개를 나눠 준다. 이어서 받는 첫 요청은 실패한다.
class _PagedRepository extends MockReplyRepository {
  _PagedRepository()
    : super(
        records: [
          for (var i = 0; i < 45; i++)
            _record(
              '$i',
              DateTime(2026, 11, 20, 12).subtract(Duration(hours: i)),
            ),
        ],
      );
  bool failed = false;
  @override
  Future<ReplyPage> fetchReplies({
    ReplyQuery query = const ReplyQuery(),
    int size = 20,
    String? cursor,
  }) async {
    if (cursor != null && !failed) {
      failed = true;
      throw StateError('조회 실패');
    }
    return super.fetchReplies(query: query, size: size, cursor: cursor);
  }
}

ReplyRecord _record(String id, DateTime createdAt) => ReplyRecord(
  id: id,
  createdAt: createdAt,
  situation: ReviewSituation.praise,
  review: '$id번 리뷰',
  reply: '$id번 답글',
);

class _SlowDeleteRepository extends MockReplyRepository {
  final gate = Completer<void>();
  @override
  Future<void> deleteReply(String id) async {
    await gate.future;
    await super.deleteReply(id);
  }

  @override
  Future<void> deleteAllReplies({ReplyPeriod? period}) async {
    await gate.future;
    await super.deleteAllReplies(period: period);
  }
}

Future<void> open(
  WidgetTester t,
  MockReplyRepository repo,
  Widget page, {
  DateTime? now,
}) async {
  await t.pumpWidget(
    ProviderScope(
      overrides: [
        replyRepositoryProvider.overrideWithValue(repo),
        if (now != null) clockProvider.overrideWithValue(() => now),
      ],
      child: MaterialApp(
        theme: buildReplyTheme(),
        home: Scaffold(body: page),
      ),
    ),
  );
  await t.pump();
}

Future<void> tap(WidgetTester t, String label) =>
    tapOn(t, find.text(label).first);

Future<void> tapOn(WidgetTester t, Finder target) async {
  await t.ensureVisible(target);
  await t.pumpAndSettle();
  await t.tap(target.hitTestable());
  await t.pumpAndSettle();
}

void small(WidgetTester t) {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = const Size(320, 568);
  t.platformDispatcher.textScaleFactorTestValue = 2;
  addTearDown(() {
    t.view.reset();
    t.platformDispatcher.clearTextScaleFactorTestValue();
  });
}

/// 홈의 공지에도 [전체보기]가 있어 최근 만든 답글의 것만 찾는다.
final _allReplies = find.descendant(
  of: find.byType(RecentRepliesSection),
  matching: find.text('전체보기'),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadFont);

  testWidgets('홈 → 히스토리 → 상세 복사와 삭제 → 목록과 홈에 반영', (t) async {
    final repo = MockReplyRepository();
    final first = await repo.fetchReply('sample-1');
    String? copied;
    final messenger = t.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') copied = call.arguments['text'];
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
    );
    await t.pumpWidget(
      ProviderScope(
        overrides: [replyRepositoryProvider.overrideWithValue(repo)],
        child: const ReplyApp(initialLocation: '/'),
      ),
    );
    await t.pumpAndSettle();
    await t.scrollUntilVisible(_allReplies, 250);
    await t.pumpAndSettle();
    expect(find.byType(ReplyHistoryRow), findsNWidgets(3));
    await tapOn(t, _allReplies);
    expect(find.text('답글 4개'), findsOneWidget);
    await tap(t, first.review!);
    expect(find.text('고객님 리뷰'), findsOneWidget);
    await tap(t, '답글 복사');
    expect(copied, first.reply);
    await t.pump(const Duration(seconds: 3));
    await t.pumpAndSettle();
    await tap(t, '이 기록 삭제하기');
    await tap(t, '취소');
    expect(await repo.fetchReply(first.id), same(first));
    await tap(t, '이 기록 삭제하기');
    await tap(t, '삭제하기');
    expect(find.text('답글 3개'), findsOneWidget);
    expect(find.text(first.review!), findsNothing);
    await t.tap(find.byTooltip('뒤로가기'));
    await t.pumpAndSettle();
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.text(first.review!), findsNothing);
    expect(find.byType(ReplyHistoryRow), findsNWidgets(3));
    await tap(t, (await repo.fetchReply('sample-2')).review!);
    expect(find.text('답글 상세'), findsOneWidget);
    await t.tap(find.byTooltip('뒤로가기'));
    await t.pumpAndSettle();
  });

  testWidgets('검색과 필터를 고른 채 전체 삭제하면 모두 지운다고 알린다', (t) async {
    final repo = MockReplyRepository();
    await open(t, repo, const ReplyHistoryScreen());
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), '케이크');
    await t.pump();
    await tap(t, '검색');
    expect(find.text('답글 1개'), findsOneWidget);
    await tap(t, '칭찬');
    expect(find.textContaining('검색 결과가 없어요'), findsOneWidget);
    expect(find.text('전체 삭제'), findsNothing);
    await tap(t, '불만');
    expect(find.text('답글 1개'), findsOneWidget);
    await t.enterText(find.byType(TextField), '');
    await t.pumpAndSettle();
    expect(find.text('답글 3개'), findsOneWidget);

    const notice = '지금 보이는 답글뿐 아니라\n모든 답글이 삭제돼요.\n';
    const description = '삭제하면 되돌릴 수 없고\n월별 리포트 집계에서도 빠져요.';
    await tap(t, '전체 삭제');
    expect(find.text('답글 기록을 모두 삭제할까요?'), findsOneWidget);
    expect(find.text('$notice$description'), findsOneWidget);
    await tap(t, '취소');
    expect(repo.records, hasLength(4));

    await tap(t, '전체');
    await tap(t, '전체 삭제');
    expect(find.text(description), findsOneWidget);
    await tap(t, '삭제하기');
    expect(find.text('아직 만든 답글이 없어요'), findsOneWidget);
    expect(find.text('전체 삭제'), findsNothing);
  });

  testWidgets('불만을 고르면 원인과 건수를 보여 주고 원인은 하나만 고른다', (t) async {
    await open(t, MockReplyRepository(), const ReplyHistoryScreen());
    await t.pumpAndSettle();
    ReplyPillType? type(String label) =>
        t.widget<ReplyButton>(find.widgetWithText(ReplyButton, label)).type;
    expect(find.text('포장 1'), findsNothing);
    await tap(t, '불만');
    expect(find.text('답글 2개'), findsOneWidget);
    await tap(t, '포장 1');
    await tap(t, '위생 1');
    expect(
      (type('포장 1'), type('위생 1')),
      (ReplyPillType.light, ReplyPillType.dark),
    );
    expect(find.text('답글 1개'), findsOneWidget);
    expect(find.text('음료 뚜껑에 이물질이 묻어 있었어요.'), findsOneWidget);
    await tap(t, '위생 1');
    expect(find.text('답글 2개'), findsOneWidget);
    await tap(t, '위생 1');
    await tap(t, '불만');
    expect(find.text('위생 1'), findsNothing);
    expect(find.text('답글 4개'), findsOneWidget);
  });

  testWidgets('날짜로 기간을 골라 찾고 그 기간의 답글만 지운다', (t) async {
    final repo = MockReplyRepository(
      records: [
        for (final day in [9, 10, 15, 20, 21])
          _record('$day', DateTime(2026, 11, day, 23, 30)),
      ],
    );
    await open(
      t,
      repo,
      const ReplyHistoryScreen(),
      now: DateTime(2026, 11, 21, 23, 50),
    );
    await t.pumpAndSettle();
    expect(find.text('오늘'), findsOneWidget);
    IconButton month(String label) => t.widget(
      find.ancestor(
        of: find.byTooltip(label),
        matching: find.byType(IconButton),
      ),
    );

    await tapOn(t, find.byTooltip('날짜로 찾기'));
    expect(find.text('날짜로 찾기'), findsOneWidget);
    expect(month('이전 달').onPressed, isNotNull);
    expect(month('다음 달').onPressed, isNull);
    await tap(t, '22');
    expect(find.text('시작하는 날을 골라 주세요'), findsOneWidget, reason: '앞날은 못 고른다');
    await tap(t, '10');
    await tap(t, '20');
    await tap(t, '이 기간 답글 보기');
    expect(find.text('11.10~11.20'), findsOneWidget);
    expect(find.text('답글 3개'), findsOneWidget);

    await tap(t, '칭찬');
    await tap(t, '전체 삭제');
    expect(
      find.text('지금 보이는 답글뿐 아니라\n고른 기간의 답글이 모두 삭제돼요.\n삭제하면 되돌릴 수 없어요.'),
      findsOneWidget,
    );
    await tap(t, '취소');
    await tap(t, '칭찬');
    await tap(t, '전체 삭제');
    expect(find.text('11월 10일~11월 20일\n답글만 삭제할까요?'), findsOneWidget);
    expect(find.text('고른 기간의 답글 3개만 삭제돼요.\n삭제하면 되돌릴 수 없어요.'), findsOneWidget);
    await tap(t, '삭제하기');
    expect(find.text('검색 결과가 없어요'), findsOneWidget);
    await tapOn(
      t,
      find.byWidgetPredicate(
        (widget) => widget is ReplyIcon && widget.glyph == ReplyGlyph.close,
      ),
    );
    expect(find.text('11.10~11.20'), findsNothing);
    expect(find.text('답글 2개'), findsOneWidget);
    expect(repo.records.map((record) => record.id), ['21', '9']);
  });

  testWidgets('하루만 고르거나 올해가 아니면 기간을 그에 맞게 쓴다', (t) async {
    await open(
      t,
      MockReplyRepository(records: [_record('old', DateTime(2026, 12, 31, 9))]),
      const ReplyHistoryScreen(),
      now: DateTime(2027, 1, 5),
    );
    await t.pumpAndSettle();
    await tapOn(t, find.byTooltip('날짜로 찾기'));
    await tapOn(t, find.byTooltip('이전 달'));
    await tap(t, '31');
    await tap(t, '31');
    await tap(t, '이 기간 답글 보기');
    expect(find.text('2026.12.31'), findsOneWidget);
    await tap(t, '전체 삭제');
    expect(find.text('2026년 12월 31일\n답글만 삭제할까요?'), findsOneWidget);
    await tap(t, '취소');
    // 다시 열면 고른 기간부터 보여 준다.
    await tapOn(t, find.byTooltip('날짜로 찾기'));
    expect(find.text('2026.12'), findsOneWidget);
    expect(find.text('2026.12.31(목)'), findsOneWidget);
  });

  testWidgets('검색칸을 누르면 날짜 버튼 자리에 검색 버튼이 나온다', (t) async {
    await open(t, MockReplyRepository(), const ReplyHistoryScreen());
    await t.pumpAndSettle();
    final date = find.byTooltip('날짜로 찾기');
    expect(date, findsOneWidget);
    expect(find.text('검색'), findsNothing);
    await t.tap(find.byType(TextField));
    await t.pumpAndSettle();
    expect(date, findsNothing);
    expect(find.text('검색'), findsOneWidget);
    await t.enterText(find.byType(TextField), '케이크');
    await t.pump();
    await tap(t, '검색');
    expect(date, findsOneWidget);
    expect(find.text('검색'), findsNothing);
  });

  testWidgets('목록 끝에서 다음 답글을 받고, 실패하면 그 자리에서 다시 시도한다', (t) async {
    await open(t, _PagedRepository(), const ReplyHistoryScreen());
    await t.pumpAndSettle();
    expect(find.text('답글 45개'), findsOneWidget);
    final list = find.byType(Scrollable).first;
    final retry = find.text('다시 시도');
    await t.scrollUntilVisible(retry, 300, scrollable: list);
    expect(find.text('19번 답글'), findsOneWidget);
    await tapOn(t, retry);
    await t.scrollUntilVisible(
      find.text('44번 답글'),
      300,
      scrollable: list,
      maxScrolls: 100,
    );
    await t.pumpAndSettle();
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(retry, findsNothing);
  });

  testWidgets('리뷰 없이 다듬은 답글은 태그와 리뷰 칸 없이 보여 준다', (t) async {
    final repo = MockReplyRepository(
      records: [
        ReplyRecord(
          id: 'polished',
          createdAt: DateTime(2026, 11, 20, 9),
          reply: '다듬은 답글',
        ),
      ],
    );
    await open(t, repo, const ReplyHistoryScreen());
    await t.pumpAndSettle();
    expect(find.text('다듬은 답글'), findsOneWidget);
    expect(find.byType(SituationTag), findsNothing);
    await open(t, repo, const ReplyDetailScreen(replyId: 'polished'));
    await t.pumpAndSettle();
    expect(find.text('보낸 답글'), findsOneWidget);
    expect(find.byType(SituationTag), findsNothing);
    expect(find.text('고객님 리뷰'), findsNothing);

    // 리뷰를 다음 줄에 두는 좁은 화면에서도 빈 줄을 남기지 않는다.
    small(t);
    await open(t, repo, const ReplyHistoryScreen());
    await t.pumpAndSettle();
    expect(find.text('다듬은 답글'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(ReplyHistoryRow),
        matching: find.text(''),
      ),
      findsNothing,
    );
  });

  testWidgets('로딩, 불러오기 실패와 재시도, 전체 삭제 실패 시 원본 유지', (t) async {
    final repo = _FailingRepository();
    await open(t, repo, const ReplyHistoryScreen());
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    repo.first.completeError(StateError('조회 실패'));
    await t.pumpAndSettle();
    await tap(t, '다시 시도');
    expect(repo.calls, 2);
    await tap(t, '전체 삭제');
    await tap(t, '삭제하기');
    expect(find.textContaining('삭제하지 못했어요'), findsOneWidget);
    expect(find.text('답글 4개'), findsOneWidget);
    expect(repo.records, hasLength(4));
  });

  testWidgets('개별 삭제 실패 시 상세를 유지하고 재시도할 수 있다', (t) async {
    final repo = _FailingRepository();
    await open(t, repo, const ReplyDetailScreen(replyId: 'sample-1'));
    await t.pumpAndSettle();
    await tap(t, '이 기록 삭제하기');
    await tap(t, '삭제하기');
    expect(find.textContaining('삭제하지 못했어요'), findsOneWidget);
    expect(
      find.text((await repo.fetchReply('sample-1')).review!),
      findsOneWidget,
    );
    await tap(t, '이 기록 삭제하기');
    expect(find.text('삭제하기'), findsOneWidget);
    await tap(t, '취소');
  });

  for (final all in [false, true]) {
    testWidgets('${all ? '전체' : '개별'} 삭제가 끝나기 전에 연 상세는 삭제 후 내용을 지운다', (
      t,
    ) async {
      final repo = _SlowDeleteRepository();
      final review = (await repo.fetchReply('sample-1')).review!;
      await t.pumpWidget(
        ProviderScope(
          overrides: [replyRepositoryProvider.overrideWithValue(repo)],
          child: const ReplyApp(initialLocation: '/'),
        ),
      );
      await t.pumpAndSettle();
      await t.scrollUntilVisible(_allReplies, 250);
      await tapOn(t, _allReplies);
      if (all) {
        await tap(t, '전체 삭제');
        await tap(t, '삭제하기');
      } else {
        await tap(t, review);
        await tap(t, '이 기록 삭제하기');
        await tap(t, '삭제하기');
        await t.tap(find.byTooltip('뒤로가기'));
        await t.pumpAndSettle();
      }
      await tap(t, review);
      expect(find.byType(ReplyDetailScreen), findsOneWidget);
      expect(find.text(review), findsOneWidget);

      repo.gate.complete();
      await t.pumpAndSettle();
      expect(find.byType(ReplyDetailScreen), findsOneWidget);
      expect(find.text(review), findsNothing);
      expect(find.text('답글 기록을 찾을 수 없어요.'), findsOneWidget);

      for (var i = 0; i < 2; i++) {
        await t.tap(find.byTooltip('뒤로가기'));
        await t.pumpAndSettle();
      }
      expect(find.byType(HomeScreen), findsOneWidget);
    });
  }

  testWidgets('삭제 후 닫히는 상세에 오류 문구가 잠깐 보이지 않는다', (t) async {
    await open(t, MockReplyRepository(), const ReplyHistoryScreen());
    await t.pumpAndSettle();
    Navigator.of(t.element(find.byType(ReplyHistoryScreen))).push<void>(
      MaterialPageRoute(
        builder: (_) => const ReplyDetailScreen(replyId: 'sample-1'),
      ),
    );
    await t.pumpAndSettle();
    await tap(t, '이 기록 삭제하기');
    await t.tap(find.text('삭제하기'));
    var frames = 0;
    while (find.byType(ReplyDetailScreen).evaluate().isNotEmpty) {
      expect(find.text('답글 기록을 찾을 수 없어요.'), findsNothing);
      await t.pump(const Duration(milliseconds: 30));
      expect(++frames, lessThan(100));
    }
    expect(find.text('답글 3개'), findsOneWidget);
  });

  testWidgets('없는 상세 기록 오류 표시', (t) async {
    await open(
      t,
      MockReplyRepository(),
      const ReplyDetailScreen(replyId: 'missing'),
    );
    await t.pumpAndSettle();
    expect(find.text('답글 기록을 찾을 수 없어요.'), findsOneWidget);
    expect(find.text('이 기록 삭제하기'), findsNothing);
  });

  testWidgets('320 너비와 2배 글자에서 홈 빈 상태 및 외부 콜백', (t) async {
    small(t);
    final hits = <String>[];
    await open(
      t,
      MockReplyRepository(records: []),
      HomeScreen(
        onUsage: () => hits.add('사용량'),
        onNoticeEdit: () => hits.add('편집'),
        onKeyboardGuide: () => hits.add('도움말'),
      ),
    );
    await t.pumpAndSettle();
    await tap(t, '남은 AI 답글');
    for (final label in ['전체보기', '키보드 사용법 보기']) {
      await t.scrollUntilVisible(find.text(label), 200);
      await t.pumpAndSettle();
      await tap(t, label);
    }
    expect(_allReplies, findsNothing);
    expect(hits, ['사용량', '편집', '도움말']);
    expect(t.takeException(), isNull);
  });

  testWidgets('320 너비와 2배 글자에서 키보드를 띄우고 긴 한글 검색', (t) async {
    small(t);
    await open(t, MockReplyRepository(), const ReplyHistoryScreen());
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), '가나다라마바사' * 15);
    t.view.viewInsets = const FakeViewPadding(bottom: 260);
    await t.pumpAndSettle();
    expect(t.testTextInput.isVisible, isTrue);
    expect(t.getBottomRight(find.text('검색')).dy, lessThanOrEqualTo(308));
    await t.tap(find.text('검색').hitTestable());
    t.view.resetViewInsets();
    await t.pumpAndSettle();
    await t.scrollUntilVisible(
      find.textContaining('검색 결과가 없어요'),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    expect(t.takeException(), isNull);
  });

  testWidgets('320 너비와 2배 글자에서 원인과 기간을 고르고 지운다', (t) async {
    small(t);
    final repo = MockReplyRepository(
      records: [
        ReplyRecord(
          id: 'late',
          createdAt: DateTime(2026, 12, 31, 9),
          situation: ReviewSituation.complaint,
          causes: const [ReviewCause.missing, ReviewCause.delay],
          urgent: true,
          reply: '늦어서 죄송해요.',
        ),
      ],
    );
    await open(t, repo, const ReplyHistoryScreen(), now: DateTime(2027, 1, 5));
    await t.pumpAndSettle();
    await tapOn(t, find.byTooltip('날짜로 찾기'));
    await tapOn(t, find.byTooltip('이전 달'));
    await tap(t, '1');
    await tap(t, '31');
    await tap(t, '이 기간 답글 보기');
    expect(find.text('2026.12.1~2026.12.31'), findsOneWidget);
    await tap(t, '불만');
    await tap(t, '누락/오배송 1');
    await tap(t, '전체 삭제');
    await tap(t, '삭제하기');
    expect(repo.records, isEmpty);
    expect(t.takeException(), isNull);
  });

  testWidgets('긴 한글과 확대 글자에서 상세 하단과 확인 버튼에 접근한다', (t) async {
    small(t);
    final content = '테스트용 합성 문장입니다. ' * 20;
    final record = ReplyRecord(
      id: 'long',
      createdAt: DateTime(2026, 12, 25),
      situation: ReviewSituation.severe,
      causes: const [ReviewCause.missing, ReviewCause.delay],
      urgent: true,
      review: content,
      reply: content,
    );
    await open(
      t,
      MockReplyRepository(records: [record]),
      const ReplyDetailScreen(replyId: 'long'),
    );
    await t.pumpAndSettle();
    await tap(t, '이 기록 삭제하기');
    await tap(t, '취소');
    expect(t.takeException(), isNull);
  });
  for (final count in [0, 1, 3, 4]) {
    testWidgets('390×844에서 기록 $count건의 최근 목록, 전체보기, 마지막 행 노출', (t) async {
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(390, 844);
      t.view.padding = const FakeViewPadding(top: 47, bottom: 34);
      addTearDown(t.view.reset);
      final records = MockReplyRepository().records.take(count).toList();
      final repo = MockReplyRepository(records: records);
      await open(
        t,
        repo,
        const Scaffold(
          body: SafeArea(child: HomeScreen()),
          bottomNavigationBar: SizedBox(height: 80),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('리플리 카페 사장님,'), findsOneWidget);
      expect(t.getTopLeft(find.text('남은 AI 답글')).dy, closeTo(227, 3));
      await t.drag(find.byType(ListView), const Offset(0, -650));
      await t.pumpAndSettle();
      final visible = records.take(3);
      expect(find.byType(ReplyHistoryRow), findsNWidgets(visible.length));
      expect(_allReplies, count == 0 ? findsNothing : findsOneWidget);
      final last = count == 0
          ? find.text('키보드 사용법 보기')
          : find.text(visible.last.reply);
      expect(t.getBottomLeft(last).dy, lessThanOrEqualTo(844 - 80));
      expect(last.hitTestable(), findsOneWidget);
    });
  }

  testWidgets('가게명 대체 문구, 고정 우선 공지 3개, 각 홈 콜백 한 번 호출', (t) async {
    final calls = <String>[];
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          homeSummaryProvider.overrideWithValue((
            storeName: '  ',
            month: 1,
            remaining: 21,
            refillDate: '2월 1일',
            notices: <HomeNotice>[
              for (final name in ['첫째', '둘째', '셋째'])
                (text: name, period: '1월 31일까지', pinned: false),
              (text: '고정 공지', period: null, pinned: true),
            ],
          )),
          reportBannerProvider.overrideWithValue(
            const AsyncData(YearMonth(2026, 12)),
          ),
        ],
        child: MaterialApp(
          theme: buildReplyTheme(),
          home: Scaffold(
            body: HomeScreen(
              onTicket: () => calls.add('크레딧'),
              onNotification: () => calls.add('알림'),
              onUsage: () => calls.add('사용량'),
              onReport: (month) => calls.add('$month 리포트'),
              onNoticeEdit: () => calls.add('편집'),
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('사장님,'), findsOneWidget);
    expect(
      t.getTopLeft(find.text('고정 공지')).dy,
      lessThan(t.getTopLeft(find.text('첫째')).dy),
    );
    expect(find.text('셋째'), findsNothing);
    for (final tip in ['크레딧', '알림']) {
      await t.tap(find.byTooltip(tip));
      await t.pumpAndSettle();
    }
    await tap(t, '남은 AI 답글');
    await tap(t, '12월 리포트가 도착했어요');
    await tap(t, '전체보기');
    expect(calls, ['크레딧', '알림', '사용량', '2026-12 리포트', '편집']);
  });

  testWidgets('마이 탭의 연결 지점에서 공용 히스토리를 열고 마이로 복귀', (t) async {
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          replyRepositoryProvider.overrideWithValue(MockReplyRepository()),
        ],
        child: const ReplyApp(initialLocation: '/'),
      ),
    );
    await t.pumpAndSettle();
    await tap(t, '마이');
    await t.scrollUntilVisible(find.text('답글 내역'), 160);
    await tap(t, '답글 내역');
    await t.pumpAndSettle();
    expect(find.byType(ReplyHistoryScreen), findsOneWidget);
    await t.tap(find.byTooltip('뒤로가기'));
    await t.pumpAndSettle();
    expect(find.byType(MyScreen), findsOneWidget);
    await tap(t, '홈');
  });
  testWidgets('홈의 최근 답글만 오류가 발생하면 나머지 카드는 유지하고 재시도한다', (t) async {
    final repo = _FailingRepository();
    await open(t, repo, const HomeScreen());
    await t.scrollUntilVisible(find.text('최근 만든 답글'), 200);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    repo.first.completeError(StateError('조회 실패'));
    await t.pumpAndSettle();
    expect(find.text('답글에 함께 들어가는 공지'), findsOneWidget);
    await tap(t, '다시 시도');
    expect(find.byType(ReplyHistoryRow), findsNWidgets(3));
    expect(repo.calls, 2);
  });

  testWidgets('키보드 검색 제출 후 필터를 초기화해도 검색어는 유지한다', (t) async {
    await open(t, MockReplyRepository(), const ReplyHistoryScreen());
    await t.pumpAndSettle();
    await tap(t, '요구');
    await t.enterText(find.byType(TextField), '받침');
    await t.testTextInput.receiveAction(TextInputAction.search);
    await t.pumpAndSettle();
    expect(find.textContaining('검색 결과가 없어요'), findsOneWidget);
    await tap(t, '전체');
    expect(find.text('답글 1개'), findsOneWidget);
    expect(t.widget<TextField>(find.byType(TextField)).controller!.text, '받침');
  });
}
