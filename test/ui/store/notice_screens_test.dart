import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:reply/app/reply_app.dart';
import 'package:reply/data/clock.dart';
import 'package:reply/data/repositories/notice_repository.dart';
import 'package:reply/domain/models/store_notice.dart';
import 'package:reply/ui/core/reply_buttons.dart';
import 'package:reply/ui/core/reply_feedback.dart';
import 'package:reply/ui/core/reply_theme.dart';
import 'package:reply/ui/core/reply_tokens.dart';
import 'package:reply/ui/history/reply_history_view_model.dart';
import 'package:reply/ui/home/home_screen.dart';
import 'package:reply/ui/report/view_models/report_view_model.dart';
import 'package:reply/ui/report/widgets/report_sections.dart';
import 'package:reply/ui/store/view_models/notice_board_view_model.dart';
import 'package:reply/ui/store/views/notice_edit_row.dart';
import 'package:reply/ui/store/views/notice_empty_card.dart';
import 'package:reply/ui/store/views/notice_form_screen.dart';
import 'package:reply/ui/store/views/notice_list_screen.dart';
import 'package:reply/ui/store/views/notice_switch.dart';
// 테스트용 메모리 저장소만 쓰므로 직접 의존성으로 추가하지 않는다.
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import '../../mock_repositories.dart';
import '../../mock_reply_repository.dart';
import '../../report_support.dart';
import '../core/widget_support.dart';

final _today = DateTime(2026, 11, 22, 9, 41);
var _now = _today;

class _FakeNoticeRepository extends MockNoticeRepository {
  _FakeNoticeRepository() : super(_today);
  bool failFetch = false;
  Duration fetchDelay = Duration.zero;
  bool failSave = false;
  Exception? saveError;
  Duration saveDelay = Duration.zero;

  @override
  Future<NoticeBoard> fetch() async {
    if (fetchDelay > Duration.zero) await Future<void>.delayed(fetchDelay);
    if (failFetch) throw Exception('불러오기 실패');
    return super.fetch();
  }

  @override
  Future<void> reorder(List<int> ids) =>
      saveError == null ? super.reorder(ids) : Future.error(saveError!);

  @override
  Future<void> save(NoticeBoard board) async {
    if (saveDelay > Duration.zero) await Future<void>.delayed(saveDelay);
    if (saveError case final error?) throw error;
    if (failSave) throw Exception('저장 실패');
    return super.save(board);
  }
}

late GoRouter _router;

Future<void> _open(
  WidgetTester tester,
  _FakeNoticeRepository repository, {
  String location = '/notices',
  Object? extra,
}) async {
  _router = GoRouter(
    initialLocation: location,
    initialExtra: extra,
    routes: [
      GoRoute(
        path: '/',
        builder: (context, _) => Scaffold(
          body: HomeScreen(
            onNoticeEdit: () => context.push('/notices'),
            onNoticeAdd: () => context.push('/notices/new'),
          ),
        ),
      ),
      GoRoute(path: '/notices', builder: (_, _) => const NoticeListScreen()),
      GoRoute(
        path: '/notices/new',
        builder: (_, state) =>
            NoticeFormScreen(recommended: state.extra as String? ?? ''),
      ),
      GoRoute(
        path: '/notices/:id',
        builder: (_, state) =>
            NoticeFormScreen(noticeId: int.parse(state.pathParameters['id']!)),
      ),
    ],
  );
  addTearDown(_router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        noticeRepositoryProvider.overrideWithValue(repository),
        replyRepositoryProvider.overrideWithValue(MockReplyRepository()),
        clockProvider.overrideWithValue(() => _now),
      ],
      child: MaterialApp.router(
        theme: buildReplyTheme(),
        routerConfig: _router,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
  // 화면이 닫힌 직후에는 두 번 누르기를 막느라 버튼이 눌리지 않는다.
  await tester.pump(kDoubleTapTimeout);
}

List<String> _contents(WidgetTester tester) => [
  for (final row in tester.widgetList<NoticeEditRow>(
    find.byType(NoticeEditRow),
  ))
    row.notice.content,
];

bool _canPress(WidgetTester tester, String label) =>
    tester
        .widgetList<ReplyButton>(find.byType(ReplyButton))
        .singleWhere((button) => button.label == label)
        .onPressed !=
    null;

String _selectedInsertion(WidgetTester tester) => tester
    .widgetList<ReplySelectChip>(find.byType(ReplySelectChip))
    .singleWhere((chip) => chip.selected)
    .label;

const _pinned = '단체 주문은 하루 전에 전화로 말씀해 주세요.';
const _cookie = '11월 한 달간 음료 주문 시 쿠키를 드려요.';
const _dayOff = '12월 2일은 가게 정비로 하루 쉬어요.';
const _ended = '10월에는 텀블러를 가져오시면 할인해 드려요.';

StoreNotice _notice(
  int id, {
  bool isPinned = false,
  NoticeInsertion insertion = NoticeInsertion.whenRelated,
  DateTime? start,
  DateTime? end,
}) => StoreNotice(
  id: id,
  content: '공지 $id',
  isPinned: isPinned,
  insertion: insertion,
  startDate: isPinned ? null : start ?? DateTime(2026, 11, 22),
  endDate: isPinned ? null : end ?? DateTime(2026, 11, 30),
);

void main() {
  setUpAll(loadFont);

  late _FakeNoticeRepository repository;
  setUp(() {
    _now = _today;
    repository = _FakeNoticeRepository();
  });

  testWidgets('내용과 기간을 모두 채워야 새 공지를 등록한다', (tester) async {
    await _open(tester, repository);
    await _tap(tester, find.text('+ 공지 추가하기'));
    expect(find.text('공지 삭제하기'), findsNothing);
    expect(find.text('11월 22일 (일)'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '가' * 45);
    await tester.pump();
    expect(find.text('40/40'), findsOneWidget);
    expect(_canPress(tester, '등록하기'), isFalse);

    await _tap(tester, find.text('끝나는 날'));
    expect(_canPress(tester, '선택 완료'), isFalse);
    await _tap(tester, find.text('21'));
    expect(_canPress(tester, '선택 완료'), isFalse, reason: '지난 날은 고를 수 없다');
    await _tap(tester, find.text('30'));
    expect(find.text('11.22(일) ~ 11.30(월)'), findsOneWidget);
    expect(find.text('9일'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('11월 22일 ~ 11월 30일')), findsOneWidget);
    expect(find.text('시작'), findsOneWidget);
    expect(find.text('종료'), findsOneWidget);
    await _tap(tester, find.text('선택 완료'));
    expect(find.text('11월 30일 (월)'), findsOneWidget);
    await _tap(tester, find.text('등록하기'));
    expect(find.text('공지 5/10'), findsOneWidget);
    expect(_contents(tester), [_pinned, _cookie, _dayOff, '가' * 40]);
    await tester.scrollUntilVisible(find.text(_ended), 100);
    expect(_contents(tester).last, _ended);
    expect(find.text('11월 22일 ~ 11월 30일'), findsOneWidget);
    expect(find.text('마지막 수정 11월 22일'), findsOneWidget);
  });

  testWidgets('시작하는 날을 뒤로 잡으면 예정 공지가 되고 홈에도 상태를 보여 준다', (tester) async {
    await _open(tester, repository, location: '/notices/new', extra: '예정 공지');
    await _tap(tester, find.text('11월 22일 (일)'));
    await _tap(tester, find.text('25'));
    expect(find.text('끝나는 날을 골라 주세요'), findsOneWidget);
    await _tap(tester, find.text('24'));
    expect(_canPress(tester, '선택 완료'), isFalse, reason: '앞날을 누르면 새 시작하는 날이다');
    await _tap(tester, find.text('24'));
    expect(find.text('11.24(화)'), findsOneWidget);
    expect(find.text('1일'), findsOneWidget);
    await _tap(tester, find.text('선택 완료'));
    await _tap(tester, find.text('등록하기'));
    expect(find.text('예정'), findsOneWidget);
    _router.go('/');
    await tester.pumpAndSettle();
    expect(find.text('예정 공지'), findsOneWidget);
    expect(find.text('예정'), findsOneWidget);
  });

  testWidgets('이미 시작한 공지는 시작하는 날을 그대로 두고 수정한다', (tester) async {
    await _open(tester, repository);
    await _tap(tester, find.text(_cookie));
    expect(_canPress(tester, '변경 사항 저장'), isTrue);
    await _tap(tester, find.text('11월 30일 (월)'));
    await _tap(tester, find.text('28'));
    expect(find.text('11.1(일) ~ 11.28(토)'), findsOneWidget);
    expect(find.text('28일'), findsOneWidget);
    await _tap(tester, find.text('선택 완료'));
    await _tap(tester, find.text('변경 사항 저장'));
    expect(find.text('11월 1일 ~ 11월 28일'), findsOneWidget);
  });

  testWidgets('고정하면 기간 없이 맨 위에 저장한다', (tester) async {
    await _open(tester, repository);
    await _tap(tester, find.text(_dayOff));
    await _tap(tester, find.text('맨 위에 고정하기'));
    expect(find.text('노출 기간'), findsOneWidget);
    expect(find.text('12월 2일 (수)'), findsNothing, reason: '칸을 비운다');
    await _tap(tester, find.text('끝나는 날'));
    expect(find.text('선택 완료'), findsNothing, reason: '눌러도 열리지 않는다');
    await _tap(tester, find.text('맨 위에 고정하기'));
    expect(find.text('12월 2일 (수)'), findsOneWidget, reason: '고정을 풀면 날짜가 돌아온다');
    await _tap(tester, find.text('맨 위에 고정하기'));
    await _tap(tester, find.text('변경 사항 저장'));
    expect(_contents(tester), [_pinned, _dayOff, _cookie, _ended]);
    expect(
      find.textContaining(' ~ '),
      findsNWidgets(2),
      reason: '고정한 공지는 기간이 없다',
    );
  });

  testWidgets('고정이 3개면 더 고정하지 않고 알린다', (tester) async {
    await repository.save(
      NoticeBoard(
        notices: [
          for (final id in [1, 2, 3]) _notice(id, isPinned: true),
          _notice(4),
        ],
      ),
    );
    await _open(tester, repository);
    await _tap(tester, find.text('공지 4'));
    await _tap(tester, find.text('맨 위에 고정하기'));
    expect(find.textContaining('고정은 최대 3개까지 할 수 있어요'), findsOneWidget);
    expect(find.text('11월 30일 (월)'), findsOneWidget);
    await _tap(tester, find.byTooltip('뒤로가기'));
    await _tap(tester, find.text('공지 1'));
    await _tap(tester, find.text('맨 위에 고정하기'));
    await _tap(tester, find.text('맨 위에 고정하기'));
    expect(
      tester.getSemantics(find.text('맨 위에 고정하기')),
      isSemantics(isToggled: true),
      reason: '자기 자신은 세지 않는다',
    );
    await tester.pumpAndSettle(const Duration(seconds: 3));
  });

  testWidgets("'모든 답글에'는 끝난 공지를 빼고 1개만 설정한다", (tester) async {
    await repository.save(
      NoticeBoard(
        notices: [
          _notice(1),
          _notice(2),
          _notice(
            3,
            insertion: NoticeInsertion.everyReply,
            start: DateTime(2026, 9, 20),
            end: DateTime(2026, 9, 27),
          ),
        ],
      ),
    );
    await _open(tester, repository);
    await _tap(tester, find.text('공지 1'));
    expect(_selectedInsertion(tester), '관련 있을 때만');
    await _tap(tester, find.text('모든 답글에'));
    await _tap(tester, find.text('변경 사항 저장'));
    expect(find.text('모든 답글에'), findsNWidgets(2));

    await _tap(tester, find.text('공지 2'));
    await _tap(tester, find.text('모든 답글에'));
    expect(find.textContaining('1개만 설정할 수 있어요'), findsOneWidget);
    expect(_selectedInsertion(tester), '관련 있을 때만');
    await tester.pumpAndSettle(const Duration(seconds: 3));
    await _tap(tester, find.byTooltip('뒤로가기'));

    await _tap(tester, find.text('공지 3'));
    await _tap(tester, find.text('9월 27일 (일)'));
    await _tap(tester, find.text('23'));
    await _tap(tester, find.text('24'));
    await _tap(tester, find.text('선택 완료'));
    await _tap(tester, find.text('다시 등록하기'));
    expect(find.textContaining('1개만 설정할 수 있어요'), findsOneWidget);
    await tester.pumpAndSettle(const Duration(seconds: 3));
    await _tap(tester, find.text('관련 있을 때만'));
    await _tap(tester, find.text('다시 등록하기'));
    expect(find.text('종료'), findsNothing);
  });

  testWidgets('끝난 공지는 날짜를 새로 정해야 다시 등록한다', (tester) async {
    await _open(tester, repository);
    expect(find.text('종료'), findsOneWidget);
    await _tap(tester, find.bySemanticsLabel('다시 쓰기'));
    expect(find.text('끝난 공지'), findsOneWidget);
    expect(find.text('기간이 끝난 공지예요'), findsOneWidget);
    expect(_canPress(tester, '다시 등록하기'), isFalse);
    await _tap(tester, find.text('10월 31일 (토)'));
    expect(find.text('시작하는 날을 골라 주세요'), findsOneWidget);
    await _tap(tester, find.text('23'));
    await _tap(tester, find.text('29'));
    await _tap(tester, find.text('선택 완료'));
    await _tap(tester, find.text('다시 등록하기'));
    expect(find.text('종료'), findsNothing);
    expect(find.text('11월 23일 ~ 11월 29일'), findsOneWidget);
  });

  testWidgets('끝난 공지까지 10개면 추가를 막고 알린다', (tester) async {
    await repository.save(
      NoticeBoard(
        notices: [
          for (var i = 0; i < 10; i++)
            _notice(
              i,
              start: DateTime(2026, 9, 1),
              end: DateTime(2026, 9, 2 + i),
            ),
        ],
      ),
    );
    await _open(tester, repository, location: '/notices/new', extra: '추천 문구');
    expect(find.byType(TextField), findsNothing);
    expect(find.text('공지는 10개까지 등록할 수 있어요'), findsOneWidget);
    await _tap(tester, find.text('공지 목록 보기'));
    expect(find.text('공지 10/10'), findsOneWidget);
    expect(_contents(tester).first, '공지 9', reason: '최근에 끝난 공지가 위에 온다');
    expect(_canPress(tester, '공지는 10개까지 등록할 수 있어요'), isFalse);
  });

  testWidgets('10번째 공지를 등록하면 목록으로 돌아온다', (tester) async {
    await repository.save(
      NoticeBoard(notices: [for (var i = 0; i < 9; i++) _notice(i)]),
    );
    await _open(tester, repository);
    await _tap(tester, find.text('+ 공지 추가하기'));
    await tester.enterText(find.byType(TextField), '마지막');
    await _tap(tester, find.text('맨 위에 고정하기'));
    await tester.tap(find.text('등록하기'));
    await tester.pump();
    expect(find.text('공지 목록 보기'), findsNothing);
    await tester.pumpAndSettle();
    expect(find.text('공지 10/10'), findsOneWidget);
  });

  testWidgets('날짜 시트는 이번 달 앞으로 갈 수 없고 다음 달로 넘어간다', (tester) async {
    await _open(tester, repository, location: '/notices/new');
    await _tap(tester, find.text('끝나는 날'));
    IconButton previous() => tester.widget(
      find.ancestor(
        of: find.byTooltip('이전 달'),
        matching: find.byType(IconButton),
      ),
    );
    expect(previous().onPressed, isNull);
    for (var i = 0; i < 3; i++) {
      await _tap(tester, find.byTooltip('다음 달'));
    }
    expect(find.text('2027.2'), findsOneWidget);
    expect(find.text('28'), findsOneWidget);
    expect(find.text('29'), findsNothing);
    expect(previous().onPressed, isNotNull);
  });

  testWidgets('올해가 아닌 날짜는 기간 요약에 연도를 함께 쓴다', (tester) async {
    await _open(tester, repository, location: '/notices/new');
    await _tap(tester, find.text('끝나는 날'));
    await _tap(tester, find.byTooltip('다음 달'));
    await _tap(tester, find.byTooltip('다음 달'));
    await _tap(tester, find.text('5'));
    expect(find.text('11.22(일) ~ 2027.1.5(화)'), findsOneWidget);
    expect(find.text('45일'), findsOneWidget);
  });

  for (final safeBottom in [34.0, 0.0]) {
    testWidgets('안내 토스트는 하단 버튼을 가리지 않는다 (하단 $safeBottom)', (tester) async {
      tester.view.viewPadding = FakeViewPadding(bottom: safeBottom);
      tester.view.padding = FakeViewPadding(bottom: safeBottom);
      addTearDown(tester.view.reset);
      await repository.save(
        NoticeBoard(
          notices: [
            for (final id in [1, 2, 3]) _notice(id, isPinned: true),
            _notice(4),
          ],
        ),
      );
      await _open(tester, repository, location: '/notices/4');
      await _tap(tester, find.text('맨 위에 고정하기'));
      final button = find.widgetWithText(ReplyButton, '변경 사항 저장');
      expect(
        tester.getRect(button).top -
            tester.getRect(find.byType(ReplyToast)).bottom,
        closeTo(40, 1),
      );
      await _tap(tester, button);
      expect(find.byType(NoticeFormScreen), findsNothing);
    });
  }

  testWidgets('기기 시각이 뒤로 가도 나중에 등록한 공지가 홈의 맨 위에 온다', (tester) async {
    await _open(tester, repository);
    for (final content in ['먼저', '나중']) {
      _router.push('/notices/new', extra: content);
      await tester.pumpAndSettle();
      await _tap(tester, find.text('맨 위에 고정하기'));
      await _tap(tester, find.text('등록하기'));
      _now = _today.subtract(const Duration(hours: 1));
    }
    expect((await repository.fetch()).newestFirst.first.content, '나중');
  });

  testWidgets('추천 문구는 DB와 같은 방법으로 40자까지만 채운다', (tester) async {
    await _open(
      tester,
      repository,
      location: '/notices/new',
      extra: '${'가' * 39}❤️',
    );
    expect(find.text('39/40'), findsOneWidget);
    expect(find.text('가' * 39), findsOneWidget);
  });

  testWidgets('추천 문구는 채워서 열고 저장하기 전에는 목록에 넣지 않는다', (tester) async {
    const text = '음료는 한 번 더 밀봉해서 보내 드려요.';
    await _open(tester, repository, location: '/notices/new', extra: text);
    expect(find.text(text), findsOneWidget);
    expect((await repository.fetch()).notices, hasLength(4));
    await _tap(tester, find.byTooltip('뒤로가기'));
    expect(_contents(tester), isNot(contains(text)));
  });

  testWidgets('밀어서 삭제하고 모두 지우면 빈 상태를 보여 준다', (tester) async {
    await _open(tester, repository);
    for (final content in [_cookie, _dayOff, _pinned, _ended]) {
      await tester.fling(find.text(content), const Offset(-200, 0), 800);
      await tester.pumpAndSettle();
      await _tap(tester, find.text('삭제'));
      expect(find.text('이 공지를 삭제할까요?'), findsOneWidget);
      await _tap(tester, find.text('취소'));
      expect(find.text(content), findsOneWidget);
      await _tap(tester, find.text('삭제'));
      await _tap(tester, find.text('삭제하기'));
      expect(find.text(content), findsNothing);
    }
    expect(find.byType(NoticeEmptyCard), findsOneWidget);
    _router.go('/');
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('+ 공지 추가하기'), 200);
    expect(find.text('아직 등록한 공지가 없어요'), findsOneWidget);
    await _tap(tester, find.text('+ 공지 추가하기'));
    expect(find.text('공지 추가'), findsOneWidget);
  });

  testWidgets('밀어서 삭제한 뒤 새로 등록한 공지는 닫힌 채로 보인다', (tester) async {
    await _open(tester, repository);
    final notices = (await repository.fetch()).notices;
    final last = notices.reduce((a, b) => a.id > b.id ? a : b);
    await tester.ensureVisible(find.text(last.content));
    await tester.fling(find.text(last.content), const Offset(-200, 0), 800);
    await tester.pumpAndSettle();
    await _tap(tester, find.text('삭제'));
    await _tap(tester, find.text('삭제하기'));

    unawaited(_router.push('/notices/new', extra: '새 공지'));
    await tester.pumpAndSettle();
    await _tap(tester, find.text('맨 위에 고정하기'));
    await _tap(tester, find.text('등록하기'));
    expect(_contents(tester), contains('새 공지'));
    expect(
      tester
          .widgetList<NoticeEditRow>(find.byType(NoticeEditRow))
          .any((row) => row.isSwiped),
      isFalse,
    );
  });

  testWidgets('천천히 밀면 절반을 넘겼을 때만 삭제가 남고, 되돌리면 사라진다', (tester) async {
    await _open(tester, repository);
    Future<void> slide(double dx) async {
      await tester.timedDrag(
        find.text(_cookie),
        Offset(dx, 0),
        const Duration(seconds: 2),
      );
      await tester.pumpAndSettle();
    }

    await slide(-40);
    expect(find.text('삭제'), findsNothing);
    await slide(-100);
    expect(find.text('삭제'), findsOneWidget);
    await slide(100);
    expect(find.text('삭제'), findsNothing);
    expect(find.text(_cookie), findsOneWidget);
  });

  testWidgets('손잡이를 꾹 눌러 순서를 바꾸고 고정 공지는 맨 위에 남는다', (tester) async {
    await _open(tester, repository);
    final gesture = await tester.startGesture(
      tester.getCenter(find.bySemanticsLabel('순서 바꾸기').last),
    );
    await tester.pump(const Duration(milliseconds: 600));
    for (var i = 0; i < 10; i++) {
      await gesture.moveBy(const Offset(0, -25));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await gesture.up();
    await tester.pumpAndSettle();
    expect(_contents(tester), [_pinned, _dayOff, _cookie, _ended]);
  });

  testWidgets('전체 스위치를 꺼도 공지는 남고, 저장에 실패하면 되돌린다', (tester) async {
    await _open(tester, repository);
    bool isOn() => tester.widget<NoticeSwitch>(find.byType(NoticeSwitch)).value;
    await _tap(tester, find.text('답글에 공지 넣기'));
    expect(isOn(), isFalse);
    expect(_contents(tester), hasLength(4));
    double opacityOf(Finder finder) => tester
        .widgetList<Opacity>(
          find.ancestor(of: finder, matching: find.byType(Opacity)),
        )
        .fold(1, (value, widget) => value * widget.opacity);
    expect(opacityOf(find.text('공지 4/10')), 0.45);
    expect(opacityOf(find.text(_pinned)), 0.45);
    expect(opacityOf(find.text(_ended)), 0.45);
    expect(opacityOf(find.byType(NoticeSwitch)), 1);
    repository.failSave = true;
    await _tap(tester, find.byType(NoticeSwitch));
    expect(isOn(), isFalse);
    expect(find.textContaining('바꾸지 못했어요'), findsOneWidget);
  });

  testWidgets('저장하는 동안에는 내용과 고정을 바꿀 수 없다', (tester) async {
    repository
      ..failSave = true
      ..saveDelay = const Duration(milliseconds: 100);
    await _open(tester, repository);
    await _tap(tester, find.text(_cookie));
    await tester.enterText(find.byType(TextField), '바꾼 내용');
    await tester.pump();
    await tester.tap(find.text('변경 사항 저장'));
    await tester.pump();
    await tester.tap(find.byType(TextField), warnIfMissed: false);
    await tester.tap(find.byType(NoticeSwitch), warnIfMissed: false);
    await tester.pump();
    expect(tester.testTextInput.hasAnyClients, isFalse);
    await tester.pumpAndSettle();
    expect(find.textContaining('저장하지 못했어요'), findsOneWidget);
    expect(
      tester.widget<NoticeSwitch>(find.byType(NoticeSwitch)).value,
      isFalse,
    );
  });

  testWidgets('저장에 실패하면 입력을 남기고, 나갈 때 확인한다', (tester) async {
    repository.failSave = true;
    await _open(tester, repository);
    await _tap(tester, find.text(_cookie));
    await tester.enterText(find.byType(TextField), '바꾼 내용');
    await tester.pump();
    await _tap(tester, find.text('변경 사항 저장'));
    expect(find.textContaining('저장하지 못했어요'), findsOneWidget);
    expect(find.text('바꾼 내용'), findsOneWidget);
    await _tap(tester, find.byTooltip('뒤로가기'));
    await _tap(tester, find.text('나가기'));
    expect(_contents(tester), contains(_cookie));
  });

  testWidgets('수정 화면에서 확인한 뒤 삭제한다', (tester) async {
    await _open(tester, repository);
    await _tap(tester, find.text(_cookie));
    await _tap(tester, find.text('공지 삭제하기'));
    await _tap(tester, find.text('취소'));
    await _tap(tester, find.text('공지 삭제하기'));
    await _tap(tester, find.text('삭제하기'));
    expect(_contents(tester), [_pinned, _dayOff, _ended]);
  });

  testWidgets('홈에서 등록한 공지를 보여 주고, 불러오지 못하면 다시 시도한다', (tester) async {
    repository.failFetch = true;
    await _open(tester, repository, location: '/');
    await tester.drag(find.byType(ListView), const Offset(0, -400));
    await tester.pumpAndSettle();
    expect(find.text('아직 등록한 공지가 없어요'), findsNothing);
    repository.failFetch = false;
    await _tap(tester, find.text('다시 시도'));
    // 최근에 등록한 3개만 보여 주고, 그 안의 고정 공지를 맨 위에 둔다.
    double top(String text) => tester.getTopLeft(find.text(text)).dy;
    expect(top(_pinned), lessThan(top(_dayOff)));
    expect(top(_dayOff), lessThan(top(_cookie)));
    expect(find.text(_ended), findsNothing);
    expect(find.text('진행 중'), findsNWidgets(3));
    expect(find.text('11월 22일 ~ 12월 2일'), findsOneWidget);
    await _tap(tester, find.text('전체보기').first);
    expect(_contents(tester), [_pinned, _cookie, _dayOff, _ended]);
  });

  testWidgets('누르면 손잡이까지 한 줄 전체의 배경이 바뀐다', (tester) async {
    await _open(tester, repository);
    for (final content in [_cookie, _ended]) {
      final row = find.ancestor(
        of: find.text(content),
        matching: find.byType(NoticeEditRow),
      );
      final ink = find.descendant(of: row, matching: find.byType(InkWell));
      expect(tester.getRect(ink.first), tester.getRect(row));
    }
    expect(
      tester.getSemantics(find.bySemanticsLabel('다시 쓰기')),
      isSemantics(label: '다시 쓰기', isButton: true, hasTapAction: true),
    );
  });

  testWidgets('홈은 최근 3개 안의 고정 공지만 맨 위에 두고, 모든 답글에 넣는 공지를 표시한다', (tester) async {
    await repository.save(
      NoticeBoard(
        notices: [
          const StoreNotice(id: 1, content: '오래된 고정', isPinned: true),
          _notice(2, isPinned: true, insertion: NoticeInsertion.everyReply),
          _notice(3),
          _notice(4),
        ],
      ),
    );
    await _open(tester, repository, location: '/');
    double top(String text) => tester.getTopLeft(find.text(text)).dy;
    expect(top('공지 2'), lessThan(top('공지 4')));
    expect(top('공지 4'), lessThan(top('공지 3')));
    expect(find.text('오래된 고정'), findsNothing, reason: '최근 3개 밖이다');
    expect(find.text('모든 답글에'), findsOneWidget);
  });

  testWidgets('끝난 공지만 남으면 홈에서 흐리게 보여 준다', (tester) async {
    await repository.save(
      NoticeBoard(
        notices: [
          for (var day = 1; day <= 4; day++)
            _notice(
              day,
              start: DateTime(2026, 11),
              end: DateTime(2026, 11, day),
            ),
        ],
      ),
    );
    await _open(tester, repository, location: '/');
    expect(find.text('공지 4'), findsOneWidget);
    expect(find.text('공지 1'), findsNothing, reason: '최근에 등록한 3개만');
    expect(find.text('종료'), findsNWidgets(3));
    expect(find.text('11월 1일 ~ 11월 4일'), findsOneWidget);
    expect(
      tester.widget<Text>(find.text('공지 4')).style?.color,
      ReplyColors.gray400,
    );
    expect(find.byType(NoticeEmptyCard), findsNothing);
  });

  testWidgets('날짜가 지나면 홈의 상태가 바뀌고, 넣기를 끄면 안내 문구를 보여 준다', (tester) async {
    _now = DateTime(2026, 11, 30, 23, 59);
    await _open(tester, repository, location: '/');
    expect(find.text(_cookie), findsOneWidget);

    _now = DateTime(2026, 12, 1, 0, 1);
    tester.binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text(_cookie), findsOneWidget);
    expect(find.text('종료'), findsOneWidget);

    await _tap(tester, find.text('전체보기').first);
    expect(_contents(tester), [_pinned, _dayOff, _cookie, _ended]);
    await _tap(tester, find.byType(NoticeSwitch));
    await _tap(tester, find.byTooltip('뒤로가기'));
    expect(find.text(_cookie), findsNothing);
    expect(find.text('지금은 답글에 공지를 넣지 않고 있어요'), findsOneWidget);
    expect(find.textContaining("'답글에 공지 넣기'를 켜면"), findsOneWidget);
    await _tap(tester, find.text('답글에 공지 넣기 켜기'));
    expect(find.text(_cookie), findsOneWidget);
  });

  testWidgets('화면을 연 뒤 날짜가 바뀌면 지난 날짜로 저장하지 않는다', (tester) async {
    await _open(tester, repository);
    await _tap(tester, find.text(_cookie));
    await tester.enterText(find.byType(TextField), '바꾼 내용');
    await tester.pump();
    _now = DateTime(2026, 12, 1);
    await _tap(tester, find.text('변경 사항 저장'));
    expect(find.text('오늘이나 그 뒤의 날짜를 골라 주세요'), findsOneWidget);
    expect(find.text('바꾼 내용'), findsOneWidget);
    expect(_canPress(tester, '변경 사항 저장'), isFalse);
    await _tap(tester, find.text('11월 30일 (월)'));
    expect(find.text('2026.12'), findsOneWidget);
    await _tap(tester, find.text('15'));
    await _tap(tester, find.text('선택 완료'));
    await _tap(tester, find.text('변경 사항 저장'));
    expect(_contents(tester), contains('바꾼 내용'));
  });

  testWidgets('저장을 빠르게 두 번 눌러도 추가 화면이 열리지 않는다', (tester) async {
    await _open(tester, repository);
    await _tap(tester, find.text(_cookie));
    await tester.enterText(find.byType(TextField), '바꾼 내용');
    await tester.pump();
    final save = tester.getCenter(find.text('변경 사항 저장'));
    await tester.tapAt(save);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tapAt(save);
    await tester.pumpAndSettle();
    expect(find.byType(NoticeFormScreen), findsNothing);
    await _tap(tester, find.text('+ 공지 추가하기'));
    expect(find.byType(NoticeFormScreen), findsOneWidget);
  });

  testWidgets('[선택 완료]를 두 번 눌러도 공지를 저장하지 않는다', (tester) async {
    await _open(tester, repository);
    await _tap(tester, find.text(_cookie));
    await tester.enterText(find.byType(TextField), '바꾼 내용');
    await _tap(tester, find.text('11월 30일 (월)'));
    await _tap(tester, find.text('28'));
    final done = tester.getCenter(find.text('선택 완료'));
    await tester.tapAt(done);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(milliseconds: 60));
    await tester.tapAt(done);
    await tester.pumpAndSettle();
    expect(find.byType(NoticeFormScreen), findsOneWidget);
    expect((await repository.fetch()).notices[1].content, _cookie);
    await _tap(tester, find.text('변경 사항 저장'));
    expect(find.byType(NoticeFormScreen), findsNothing);
  });

  testWidgets('삭제 확인을 두 번 눌러도 뒤의 공지가 열리지 않는다', (tester) async {
    await _open(tester, repository);
    await tester.fling(find.text(_cookie), const Offset(-200, 0), 800);
    await tester.pumpAndSettle();
    await _tap(tester, find.text('삭제'));
    final delete = tester.getCenter(find.text('삭제하기'));
    await tester.tapAt(delete);
    await tester.pump(const Duration(milliseconds: 60));
    await tester.pump(const Duration(milliseconds: 150));
    await tester.tapAt(delete);
    await tester.pumpAndSettle();
    expect(_contents(tester), [_pinned, _dayOff, _ended]);
    expect(find.byType(NoticeFormScreen), findsNothing);
  });

  testWidgets('앱을 켜 둔 채 자정이 지나면 목록과 새 공지의 오늘이 함께 바뀐다', (tester) async {
    _now = DateTime(2026, 11, 30, 23, 59);
    await _open(tester, repository);
    expect(find.text('종료'), findsOneWidget);
    _now = DateTime(2026, 12, 1, 0, 0, 1);
    await tester.pump(const Duration(minutes: 2));
    await tester.pumpAndSettle();
    expect(find.text('종료'), findsNWidgets(2));
    await _tap(tester, find.text('+ 공지 추가하기'));
    expect(find.text('12월 1일 (화)'), findsOneWidget);
  });

  testWidgets("화면을 연 뒤 끝난 공지는 '모든 답글에'에 세지 않는다", (tester) async {
    await repository.save(
      NoticeBoard(
        notices: [
          _notice(
            1,
            insertion: NoticeInsertion.everyReply,
            end: DateTime(2026, 11, 22),
          ),
          _notice(2),
        ],
      ),
    );
    await _open(tester, repository);
    await _tap(tester, find.text('공지 2'));
    _now = DateTime(2026, 11, 23);
    await _tap(tester, find.text('모든 답글에'));
    expect(find.textContaining('1개만 설정할 수 있어요'), findsNothing);
    expect(_selectedInsertion(tester), '모든 답글에');
  });

  testWidgets('다시 등록할 날짜를 고른 뒤 지나가면 날짜를 다시 고르게 한다', (tester) async {
    await _open(tester, repository);
    await _tap(tester, find.text(_ended));
    await _tap(tester, find.text('10월 31일 (토)'));
    await _tap(tester, find.text('22'));
    await _tap(tester, find.text('22'));
    await _tap(tester, find.text('선택 완료'));
    _now = DateTime(2026, 11, 23);
    await _tap(tester, find.text('다시 등록하기'));
    expect(find.text('오늘이나 그 뒤의 날짜를 골라 주세요'), findsOneWidget);
  });

  testWidgets('새 공지의 기간이 지나가면 끝나는 날만 다시 골라도 등록한다', (tester) async {
    await _open(tester, repository, location: '/notices/new');
    await tester.enterText(find.byType(TextField), '새 공지');
    await _tap(tester, find.text('끝나는 날'));
    await _tap(tester, find.text('22'));
    await _tap(tester, find.text('선택 완료'));
    _now = DateTime(2026, 11, 23);
    await _tap(tester, find.text('등록하기'));
    expect(find.text('오늘이나 그 뒤의 날짜를 골라 주세요'), findsOneWidget);

    await _tap(tester, find.text('11월 22일 (일)').last);
    await _tap(tester, find.text('25'));
    await _tap(tester, find.text('선택 완료'));
    expect(find.text('11월 23일 (월)'), findsOneWidget);
    await _tap(tester, find.text('등록하기'));
    final saved = (await repository.fetch()).notices.singleWhere(
      (notice) => notice.content == '새 공지',
    );
    expect(saved.startDate, DateTime(2026, 11, 23));
    expect(saved.endDate, DateTime(2026, 11, 25));
  });

  testWidgets('저장하는 중에 목록을 바꾸면 잠시 후 다시 하도록 알린다', (tester) async {
    repository.saveDelay = const Duration(seconds: 1);
    await _open(tester, repository);
    await tester.tap(find.byType(NoticeSwitch));
    await tester.pump();
    await tester.tap(find.byType(NoticeSwitch));
    await tester.pump();
    await tester.pump();
    expect(find.textContaining('저장하는 중이에요'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
  });

  testWidgets('목록을 열어 둔 채 날짜가 바뀌면 끝난 공지로 표시한다', (tester) async {
    _now = DateTime(2026, 11, 30);
    await _open(tester, repository);
    expect(find.text('종료'), findsOneWidget);
    _now = DateTime(2026, 12, 1);
    tester.binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text('종료'), findsNWidgets(2));
  });

  testWidgets('다시 시도하는 동안 불러오는 중으로 보인다', (tester) async {
    repository.failFetch = true;
    await _open(tester, repository);
    repository.fetchDelay = const Duration(seconds: 1);
    await tester.tap(find.text('다시 시도'));
    await tester.pump();
    expect(find.text('다시 시도'), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.text('다시 시도'), findsOneWidget);
  });

  testWidgets('월별 리포트의 추천 문구를 채워서 공지 추가를 연다', (tester) async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    addTearDown(() => SharedPreferencesAsyncPlatform.instance = null);
    DateTime now() => DateTime.utc(2027, 1, 22, 3);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...mockStoreData(),
          clockProvider.overrideWithValue(now),
          reportRepositoryProvider.overrideWithValue(
            FakeReportRepository(now: now),
          ),
        ],
        child: const ReplyApp(initialLocation: '/'),
      ),
    );
    await tester.pumpAndSettle();
    final router = GoRouter.of(tester.element(find.byType(HomeScreen)));
    router.push('/reports/2026-12');
    await tester.pumpAndSettle();
    final suggestion = tester
        .widget<ReportImprovementCard>(find.byType(ReportImprovementCard))
        .improvement
        .suggestedNotice;
    await _tap(tester, find.text('공지에 반영하기'));
    expect(find.byType(NoticeFormScreen), findsOneWidget);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      suggestion,
    );
  });

  testWidgets('불러오지 못하면 다시 시도한다', (tester) async {
    repository.failFetch = true;
    await _open(tester, repository);
    expect(find.text('+ 공지 추가하기'), findsNothing);
    repository.failFetch = false;
    await _tap(tester, find.text('다시 시도'));
    expect(_contents(tester), hasLength(4));
  });

  test('등록은 됐는데 응답만 늦으면 등록한 것으로 본다', () async {
    final container = ProviderContainer.test(
      overrides: [
        noticeRepositoryProvider.overrideWithValue(repository),
        clockProvider.overrideWithValue(() => _now),
      ],
    );
    container.listen(noticeBoardViewModelProvider, (_, _) {});
    await container.read(noticeBoardViewModelProvider.future);
    final notice = _notice(9);
    await repository.save(NoticeBoard(notices: [notice]));
    repository.saveError = const NoticeBoardOutdated();
    final board = container.read(noticeBoardViewModelProvider.notifier);
    expect(await board.add(notice.withId(StoreNotice.unsavedId)), isTrue);
    expect(
      container.read(noticeBoardViewModelProvider).value!.notices.single.id,
      9,
    );
  });

  for (final (name, change)
      in <(String, Future<bool?> Function(NoticeBoardViewModel))>[
        ('추가', (board) => board.add(_notice(StoreNotice.unsavedId))),
        ('수정', (board) => board.edit(_notice(1))),
        ('순서', (board) => board.move(0, 1)),
      ]) {
    test('서버의 공지가 달라 $name에 실패하면 서버의 공지를 다시 보여 준다', () async {
      final container = ProviderContainer.test(
        overrides: [
          noticeRepositoryProvider.overrideWithValue(repository),
          clockProvider.overrideWithValue(() => _now),
        ],
      );
      container.listen(noticeBoardViewModelProvider, (_, _) {});
      await container.read(noticeBoardViewModelProvider.future);
      await repository.save(NoticeBoard(notices: [_notice(9)]));
      repository.saveError = const NoticeBoardOutdated();
      final board = container.read(noticeBoardViewModelProvider.notifier);
      expect(await change(board), isFalse);
      final notices = container
          .read(noticeBoardViewModelProvider)
          .value!
          .notices;
      expect(notices.map((notice) => notice.id), [9]);
    });
  }
}
