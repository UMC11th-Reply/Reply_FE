import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:reply/app/reply_app.dart';
import 'package:reply/data/clock.dart';
import 'package:reply/data/repositories/notice_repository.dart';
import 'package:reply/domain/models/store_notice.dart';
import 'package:reply/ui/core/reply_buttons.dart';
import 'package:reply/ui/core/reply_theme.dart';
import 'package:reply/ui/home/home_screen.dart';
import 'package:reply/ui/report/widgets/report_sections.dart';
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

import '../core/widget_support.dart';

final _today = DateTime(2026, 11, 22, 9, 41);
var _now = _today;

class _FakeNoticeRepository extends MockNoticeRepository {
  _FakeNoticeRepository() : super(_today);
  bool failFetch = false;
  Duration fetchDelay = Duration.zero;
  bool failSave = false;
  Duration saveDelay = Duration.zero;

  @override
  Future<NoticeBoard> fetch() async {
    if (fetchDelay > Duration.zero) await Future<void>.delayed(fetchDelay);
    if (failFetch) throw Exception('불러오기 실패');
    return super.fetch();
  }

  @override
  Future<void> save(NoticeBoard board) async {
    if (saveDelay > Duration.zero) await Future<void>.delayed(saveDelay);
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
            NoticeFormScreen(noticeId: state.pathParameters['id']),
      ),
    ],
  );
  addTearDown(_router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        noticeRepositoryProvider.overrideWithValue(repository),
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
}

List<String> _contents(WidgetTester tester) => [
  for (final row in tester.widgetList<NoticeEditRow>(
    find.byType(NoticeEditRow),
  ))
    row.content,
];

bool _canSave(WidgetTester tester) =>
    tester
        .widgetList<ReplyButton>(find.byType(ReplyButton))
        .singleWhere((button) => button.label == '변경 사항 저장')
        .onPressed !=
    null;

const _pinned = '단체 주문은 하루 전에 전화로 말씀해 주세요.';
const _cookie = '11월 한 달간 음료 주문 시 쿠키를 드려요.';
const _dayOff = '12월 2일은 가게 정비로 하루 쉬어요.';

void main() {
  setUpAll(loadFont);

  late _FakeNoticeRepository repository;
  setUp(() {
    _now = _today;
    repository = _FakeNoticeRepository();
  });

  testWidgets('내용과 끝나는 날을 모두 채워야 새 공지를 저장한다', (tester) async {
    await _open(tester, repository);
    await _tap(tester, find.text('+ 공지 추가하기'));
    expect(_canSave(tester), isFalse);
    await tester.enterText(find.byType(TextField), '가' * 45);
    await tester.pump();
    expect(find.text('40/40'), findsOneWidget);
    expect(_canSave(tester), isFalse);

    await _tap(tester, find.text('날짜를 선택해 주세요'));
    await _tap(tester, find.text('21'));
    expect(find.text('2026년 11월'), findsOneWidget, reason: '지난 날은 고를 수 없다');
    await _tap(tester, find.text('22'));
    expect(find.text('2026년 11월 22일 (일)'), findsOneWidget);
    await _tap(tester, find.text('변경 사항 저장'));
    expect(find.text('공지 4개'), findsOneWidget);
    expect(_contents(tester).last, '가' * 40);
    expect(find.text('마지막 수정 11월 22일'), findsOneWidget);
  });

  testWidgets('고정하면 끝나는 날 없이 맨 위에 저장한다', (tester) async {
    await _open(tester, repository);
    await _tap(tester, find.text(_dayOff));
    await _tap(tester, find.text('맨 위에 고정하기'));
    expect(find.text('끝나는 날'), findsNothing);
    await _tap(tester, find.text('변경 사항 저장'));
    expect(_contents(tester), [_pinned, _dayOff, _cookie]);
    expect(find.text('계속 노출'), findsNWidgets(2));
  });

  testWidgets('날짜 시트는 이번 달 앞으로 갈 수 없고 다음 달로 넘어간다', (tester) async {
    await _open(tester, repository, location: '/notices/new');
    await _tap(tester, find.text('날짜를 선택해 주세요'));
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
    expect(find.text('2027년 2월'), findsOneWidget);
    expect(find.text('28'), findsOneWidget);
    expect(find.text('29'), findsNothing);
    expect(previous().onPressed, isNotNull);
  });

  testWidgets('추천 문구는 채워서 열고 저장하기 전에는 목록에 넣지 않는다', (tester) async {
    const text = '음료는 한 번 더 밀봉해서 보내 드려요.';
    await _open(tester, repository, location: '/notices/new', extra: text);
    expect(find.text(text), findsOneWidget);
    expect((await repository.fetch()).notices, hasLength(3));
    await _tap(tester, find.byTooltip('뒤로가기'));
    expect(_contents(tester), isNot(contains(text)));
  });

  testWidgets('밀어서 삭제하고 모두 지우면 빈 상태를 보여 준다', (tester) async {
    await _open(tester, repository);
    for (final content in [_cookie, _dayOff, _pinned]) {
      await tester.fling(find.text(content), const Offset(-200, 0), 800);
      await tester.pumpAndSettle();
      await _tap(tester, find.text('삭제'));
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
    expect(_contents(tester), [_pinned, _dayOff, _cookie]);
  });

  testWidgets('전체 스위치를 꺼도 공지는 남고, 저장에 실패하면 되돌린다', (tester) async {
    await _open(tester, repository);
    bool isOn() => tester.widget<NoticeSwitch>(find.byType(NoticeSwitch)).value;
    await _tap(tester, find.text('답글에 공지 넣기'));
    expect(isOn(), isFalse);
    expect(_contents(tester), hasLength(3));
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
    expect(_contents(tester), [_pinned, _dayOff]);
  });

  testWidgets('홈에서 등록한 공지를 보여 주고, 불러오지 못하면 다시 시도한다', (tester) async {
    repository.failFetch = true;
    await _open(tester, repository, location: '/');
    await tester.drag(find.byType(ListView), const Offset(0, -400));
    await tester.pumpAndSettle();
    expect(find.text('아직 등록한 공지가 없어요'), findsNothing);
    repository.failFetch = false;
    await _tap(tester, find.text('다시 시도'));
    expect(find.text(_pinned), findsOneWidget);
    expect(find.text(_cookie), findsOneWidget);
    expect(find.text('12월 2일까지'), findsOneWidget);
    await _tap(tester, find.text('편집'));
    expect(_contents(tester), [_pinned, _cookie, _dayOff]);
  });

  testWidgets('홈은 끝난 공지를 빼고, 넣기를 끄면 안내 문구를 보여 준다', (tester) async {
    _now = DateTime(2026, 11, 30, 23, 59);
    await _open(tester, repository, location: '/');
    expect(find.text(_cookie), findsOneWidget);

    _now = DateTime(2026, 12, 1, 0, 1);
    tester.binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text(_cookie), findsNothing);
    expect(find.text(_pinned), findsOneWidget);

    await _tap(tester, find.text('편집'));
    expect(find.text('11월 30일에 끝났어요'), findsOneWidget);
    await _tap(tester, find.byType(NoticeSwitch));
    await _tap(tester, find.byTooltip('뒤로가기'));
    expect(find.text(_pinned), findsNothing);
    expect(find.text('답글에 공지를 넣지 않고 있어요'), findsOneWidget);
  });

  testWidgets('등록한 공지가 모두 끝나면 홈에서 알린다', (tester) async {
    await repository.save(
      NoticeBoard(
        notices: [
          StoreNotice(
            id: 'a',
            content: '끝난 공지',
            endDate: DateTime(2026, 11, 21),
          ),
        ],
      ),
    );
    await _open(tester, repository, location: '/');
    expect(find.text('끝난 공지'), findsNothing);
    expect(find.text('지금 답글에 들어가는 공지가 없어요'), findsOneWidget);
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
    expect(_canSave(tester), isFalse);
    await _tap(tester, find.text('2026년 11월 30일 (월)'));
    expect(find.text('2026년 12월'), findsOneWidget);
    await _tap(tester, find.text('15'));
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
    expect(find.text('11월 30일까지'), findsOneWidget);
    _now = DateTime(2026, 12, 1);
    tester.binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text('11월 30일에 끝났어요'), findsOneWidget);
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
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          clockProvider.overrideWithValue(() => DateTime.utc(2027, 1, 22, 3)),
        ],
        child: const ReplyApp(),
      ),
    );
    await tester.pumpAndSettle();
    final router = GoRouter.of(tester.element(find.byType(HomeScreen)));
    addTearDown(() => router.go('/'));
    router.push('/reports/2026-12');
    await tester.pumpAndSettle();
    final suggestion = tester
        .widget<ReportImprovementCard>(find.byType(ReportImprovementCard))
        .improvement
        .suggestedNotice;
    await _tap(tester, find.text('공지 추가하기'));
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
    expect(_contents(tester), hasLength(3));
  });
}
