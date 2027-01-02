import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:reply/app/reply_app.dart';
import 'package:reply/data/repositories/feedback_repository.dart';
import 'package:reply/domain/models/feedback.dart';
import 'package:reply/ui/core/reply_buttons.dart';
import 'package:reply/ui/core/reply_navigation.dart';
import 'package:reply/ui/core/reply_tokens.dart';
import 'package:reply/ui/feedback/view_models/feedback_view_model.dart';
import 'package:reply/ui/feedback/views/customer_support_screen.dart';
import 'package:reply/ui/feedback/views/feedback_detail_screen.dart';
import 'package:reply/ui/feedback/views/feedback_form_screen.dart';
import 'package:reply/ui/feedback/views/my_feedback_screen.dart';
import 'package:reply/ui/feedback/widgets/feedback_attachments.dart';

import '../mock_feedback_repository.dart';

Uint8List _image() => base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+jRZkAAAAASUVORK5CYII=',
);

class _FlakyRepository extends MockFeedbackRepository {
  _FlakyRepository({this.loseResponse = false, super.initial = const []});
  final bool loseResponse;
  int loads = 0;
  int attempts = 0;

  @override
  Future<List<FeedbackEntry>> list() async {
    if (++loads == 1) throw Exception();
    return super.list();
  }

  @override
  Future<void> submit(FeedbackDraft draft, {required String requestId}) async {
    attempts++;
    if (attempts == 1 && !loseResponse) throw Exception();
    await super.submit(draft, requestId: requestId);
    if (attempts == 1 && loseResponse) throw Exception();
  }
}

/// 문의를 받을 때마다 사진 주소가 바뀐다.
class _PhotoRepository extends MockFeedbackRepository {
  int _details = 0;

  @override
  Future<FeedbackEntry> detail(String id) async => FeedbackEntry(
    id: id,
    createdAt: DateTime(2026, 12, 30),
    draft: const FeedbackDraft(type: FeedbackType.bug, title: '제목'),
    imageUrls: ['https://test/${++_details}.png'],
  );
}

Future<void> _mount(
  WidgetTester tester,
  Widget child, {
  FeedbackRepository? repository,
  Future<Uint8List?> Function()? picker,
  double scale = 1,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        if (repository != null)
          feedbackRepositoryProvider.overrideWithValue(repository),
        if (picker != null) screenshotPickerProvider.overrideWithValue(picker),
      ],
      child: MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: child,
      ),
    ),
  );
}

/// 고객센터까지 이어지는 앱 전체.
Future<void> _mountApp(
  WidgetTester tester, {
  FeedbackRepository? repository,
  Future<Uint8List?> Function()? picker,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        feedbackRepositoryProvider.overrideWithValue(
          repository ?? MockFeedbackRepository(),
        ),
        if (picker != null) screenshotPickerProvider.overrideWithValue(picker),
      ],
      child: const ReplyApp(initialLocation: '/'),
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

bool _enabled(WidgetTester tester) =>
    tester.widget<ReplyButton>(find.byType(ReplyButton)).onPressed != null;

void main() {
  test('제목과 내용은 서버처럼 코드 포인트로 세고 네 번째 사진을 거부한다', () {
    FeedbackDraft entry(String title, String body) =>
        FeedbackDraft(type: FeedbackType.inquiry, title: title, body: body);
    expect(entry('가' * 40, '😀' * 2000).valid, isTrue);
    expect(entry('가' * 41, '😀' * 2000).valid, isFalse);
    expect(entry('가' * 40, '😀' * 2001).valid, isFalse);
    // 눈에는 한 글자여도 코드 포인트는 7개다.
    const family = '👨‍👩‍👧‍👦';
    expect(entry(family * 5, '내용').valid, isTrue);
    expect(entry(family * 6, '내용').valid, isFalse);
    FeedbackDraft bug(int images) => FeedbackDraft(
      type: FeedbackType.bug,
      title: '제목',
      body: '오류',
      reproduction: Reproduction.no,
      images: List.filled(images, Uint8List(1)),
    );
    expect(bug(3).valid, isTrue);
    expect(bug(4).valid, isFalse);
  });

  for (final type in FeedbackType.values) {
    testWidgets('${type.label} 필수값 및 공백 차단', (tester) async {
      await _mount(tester, FeedbackFormScreen(type: type));
      final fields = find.byType(TextField);
      expect(_enabled(tester), isFalse);
      await tester.enterText(fields.last, '  \n ');
      await tester.pump();
      expect(_enabled(tester), isFalse);
      if (type == FeedbackType.awkward) {
        await _tap(tester, find.text('기타'));
        expect(_enabled(tester), isTrue);
        await _tap(tester, find.text('내용이 틀려요'));
        expect(
          tester
              .widgetList<ReplySelectChip>(find.byType(ReplySelectChip))
              .where((c) => c.selected)
              .single
              .label,
          '내용이 틀려요',
        );
        await _tap(tester, find.text('내용이 틀려요'));
        await tester.enterText(fields.last, '사유 없이 본문만');
        await tester.pump();
        expect(_enabled(tester), isFalse);
        return;
      }
      await tester.enterText(fields.last, '테스트 본문');
      await tester.enterText(fields.first, '제목');
      await tester.pump();
      if (type == FeedbackType.bug) {
        expect(_enabled(tester), isFalse);
        for (final option in Reproduction.values) {
          await _tap(tester, find.text(option.label));
          expect(_enabled(tester), isTrue);
        }
      }
      expect(_enabled(tester), isTrue);
      await tester.enterText(fields.first, '   ');
      await tester.pump();
      expect(_enabled(tester), isFalse);
      await tester.enterText(fields.first, '제목');
      await tester.enterText(fields.last, '  ');
      await tester.pump();
      expect(_enabled(tester), isFalse);
    });
  }

  testWidgets('한글 조합 중 초과 제출을 막고 확정 후 40자·2000자로 제한한다', (tester) async {
    await _mount(tester, const FeedbackFormScreen(type: FeedbackType.inquiry));
    final fields = find.byType(TextField);
    await tester.enterText(fields.first, '제목');
    await tester.enterText(fields.last, '본문');
    for (final (field, limit) in [(fields.first, 40), (fields.last, 2000)]) {
      await tester.showKeyboard(field);
      final text = '가' * (limit + 1);
      final composing = TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
        composing: TextRange(start: limit, end: text.length),
      );
      tester.testTextInput.updateEditingValue(composing);
      await tester.pump();
      expect(_enabled(tester), isFalse);
      expect(find.text('${limit + 1}/$limit'), findsOneWidget);
      tester.testTextInput.updateEditingValue(
        composing.copyWith(composing: TextRange.empty),
      );
      await tester.pump();
      expect(tester.widget<TextField>(field).controller!.text, '가' * limit);
      expect(find.text('$limit/$limit'), findsOneWidget);
      expect(_enabled(tester), isTrue);
    }
    await tester.enterText(fields.first, '👨‍👩‍👧‍👦' * 6);
    await tester.pump();
    expect(find.text('42/40'), findsOneWidget);
    expect(_enabled(tester), isFalse);
  });

  testWidgets('사진 선택 중 중복 방지, 취소·권한 제한·실패 보존, 3장 삭제 후 재첨부', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    final pending = Completer<Uint8List?>();
    final png = _image();
    final photos = [png, _image(), _image(), _image()];
    int calls = 0;
    await _mount(
      tester,
      const FeedbackFormScreen(type: FeedbackType.bug),
      picker: () async {
        switch (++calls) {
          case 1:
            return pending.future;
          case 2:
            return null;
          case 3:
            throw PlatformException(code: 'photo_access_restricted');
          case 4:
            throw PlatformException(code: 'photo_access_denied');
          case 5:
            throw Exception();
          case 6:
            throw const FormatException();
          default:
            return photos[calls - 6];
        }
      },
    );
    await tester.enterText(find.byType(TextField).first, '제목');
    await tester.enterText(find.byType(TextField).last, '보존');
    await _tap(tester, find.text('네'));
    final add = find.text('+');
    await tester.tap(find.text('방금 캡처'));
    await tester.tap(add);
    await tester.pump();
    expect(calls, 1);
    expect(_enabled(tester), isFalse);
    pending.complete(png);
    await tester.pumpAndSettle();
    for (int i = 2; i <= 6; i++) {
      await _tap(tester, add);
      if (i == 3 || i == 4) expect(find.textContaining('권한'), findsOneWidget);
      if (i == 5) expect(find.textContaining('첨부하지'), findsOneWidget);
      if (i == 6) {
        expect(
          find.text('JPG, PNG, HEIC 사진만, 한 장에 10MB까지 올릴 수 있어요'),
          findsOneWidget,
        );
      }
      expect(find.text('보존'), findsOneWidget);
      expect(find.byTooltip('스크린샷 1 삭제'), findsOneWidget);
    }
    await _tap(tester, add);
    await _tap(tester, add);
    List<Uint8List> previews() => tester
        .widgetList<Image>(
          find.descendant(
            of: find.byType(FeedbackAttachments),
            matching: find.byType(Image),
          ),
        )
        .map((image) => image.image)
        .whereType<MemoryImage>()
        .map((m) => m.bytes)
        .toList();
    expect(previews(), [same(photos[0]), same(photos[1]), same(photos[2])]);
    expect(add, findsNothing);
    tester
        .widget<FeedbackAttachments>(find.byType(FeedbackAttachments))
        .onAdd();
    expect(calls, 8);
    final delete = find.byTooltip('스크린샷 2 삭제');
    await tester.tap(delete);
    await tester.tap(delete);
    await tester.pumpAndSettle();
    expect(previews(), [same(photos[0]), same(photos[2])]);
    await _tap(tester, add);
    expect(previews(), [same(photos[0]), same(photos[2]), same(photos[3])]);
    expect(_enabled(tester), isTrue);
  });

  testWidgets('목록 로딩과 실패 후 재시도로 빈 상태를 표시한다', (tester) async {
    await _mount(
      tester,
      const MyFeedbackScreen(),
      repository: _FlakyRepository(),
    );
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.pumpAndSettle();
    await _tap(tester, find.text('다시 시도'));
    expect(find.text('아직 보낸 문의가 없어요.'), findsOneWidget);
  });

  for (final lost in [false, true]) {
    testWidgets('${lost ? "응답 유실" : "전송 실패"} 후 버그 입력·첨부 유지 및 한 건만 등록', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(390, 844);
      addTearDown(tester.view.reset);
      final repo = _FlakyRepository(loseResponse: lost)..loads = 1;
      final png = _image();
      await _mountApp(tester, repository: repo, picker: () async => png);
      Future<void> tap(String label) => _tap(tester, find.text(label));
      await tap('마이');
      await _tap(tester, find.byTooltip('설정'));
      await tap('고객센터');
      await tap('버그 신고');
      await tap('아니요');
      await tester.enterText(find.byType(TextField).first, '임시 제목');
      await tester.enterText(find.byType(TextField).last, '첨부 확인');
      await tap('+');
      await tap('보내기');
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(find.text('보내지 못했어요. 다시 시도해 주세요'), findsOneWidget);
      expect(find.text('임시 제목'), findsOneWidget);
      expect(find.text('첨부 확인'), findsOneWidget);
      expect(find.byTooltip('스크린샷 1 삭제'), findsOneWidget);
      await tap('아니요');
      await tester.tap(find.text('보내기'));
      await tester.tap(find.text('보내기'));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(repo.attempts, 2);
      expect(find.text('1건'), findsOneWidget);
      await tap('내 문의');
      await tap('임시 제목');
      expect(find.textContaining('아니요'), findsOneWidget);
      expect(find.textContaining('앱 버전'), findsOneWidget);
      expect(
        find.image(const NetworkImage('https://test/0.png')),
        findsOneWidget,
      );
      for (int i = 0; i < 4; i++) {
        await _tap(tester, find.byTooltip('뒤로가기'));
      }
      await tap('홈');
    });
  }

  testWidgets('불러오지 못한 사진을 누르면 새 주소를 받아 다시 불러온다', (tester) async {
    final semantics = tester.ensureSemantics();
    Finder photo(int n) => find.image(NetworkImage('https://test/$n.png'));
    await _mount(
      tester,
      const FeedbackDetailScreen(feedbackId: '1'),
      repository: _PhotoRepository(),
    );
    await tester.pumpAndSettle();
    expect(photo(1), findsOneWidget);
    final retry = find.bySemanticsLabel('사진 다시 불러오기');
    expect(
      tester.getSemantics(retry),
      isSemantics(isButton: true, hasTapAction: true),
    );
    await _tap(tester, retry);
    expect(photo(1), findsNothing);
    expect(photo(2), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('작성 유형 교체와 이탈 뒤 늦은 사진 선택 결과가 다음 화면에 남지 않는다', (tester) async {
    final pending = Completer<Uint8List?>();
    await _mountApp(tester, picker: () => pending.future);
    final router =
        tester.widget<MaterialApp>(find.byType(MaterialApp)).routerConfig!
            as GoRouter;
    Future<void> go(String path) async {
      router.go(path);
      await tester.pumpAndSettle();
    }

    const base = CustomerSupportScreen.path;
    await go('$base/new/bug');
    await _tap(tester, find.text('네'));
    await tester.enterText(find.byType(TextField).last, '첫 작성');
    await _tap(tester, find.text('+'));
    await _tap(tester, find.byTooltip('뒤로가기'));
    expect(find.text('버그 신고'), findsOneWidget);
    await go('$base/new/praise');
    pending.complete(_image());
    await tester.pumpAndSettle();
    expect(find.text('첫 작성'), findsNothing);
    await tester.enterText(find.byType(TextField).first, '제목');
    await tester.enterText(find.byType(TextField).last, '칭찬');
    await tester.pump();
    expect(_enabled(tester), isTrue);
    await go('$base/new/bug');
    expect(find.text('칭찬'), findsNothing);
    expect(find.text('방금 캡처'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, '제목');
    await tester.enterText(find.byType(TextField).last, '재진입');
    await tester.pump();
    expect(_enabled(tester), isFalse);
    await go('/');
  });

  testWidgets('응답 유실 후 수정한 문의는 새 요청이며 완료 때 다른 화면을 닫지 않는다', (tester) async {
    final repo = _FlakyRepository(loseResponse: true)..loads = 1;
    await _mountApp(tester, repository: repo);
    final router =
        tester.widget<MaterialApp>(find.byType(MaterialApp)).routerConfig!
            as GoRouter;
    const base = CustomerSupportScreen.path;
    router.go('$base/new/suggestion');
    await tester.pumpAndSettle();
    final field = find.byType(TextField).first;
    await tester.enterText(find.byType(TextField).last, '내용');
    await tester.enterText(field, '첫 의견');
    await tester.pump();
    await tester.tap(find.text('보내기'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.text('보내지 못했어요. 다시 시도해 주세요'), findsOneWidget);
    await tester.enterText(field, '수정 의견');
    await tester.pump();
    await tester.tap(find.text('보내기'));
    await tester.pump();
    router.go('$base/inquiries');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.byType(MyFeedbackScreen), findsOneWidget);
    expect(find.text('수정 의견'), findsOneWidget);
    expect(find.text('첫 의견'), findsOneWidget);
    router.go(base);
    await tester.pumpAndSettle();
    expect(find.text('2건'), findsOneWidget);
    router.go('/');
    await tester.pumpAndSettle();
  });

  testWidgets('설정 → 작성 → 고객센터 건수 및 최신순 → 미답변·답변 상세 → 복귀', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    await _mountApp(tester);
    Future<void> tap(String label) => _tap(tester, find.text(label));
    Future<void> back() => _tap(tester, find.byTooltip('뒤로가기'));
    await tap('마이');
    await _tap(tester, find.byTooltip('설정'));
    await tap('고객센터');
    expect(find.byType(ReplyBottomNavigation), findsNothing);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();
    expect(find.text('3건'), findsOneWidget);
    await tap('답글이 어색해요');
    await tap('기타');
    await tester.tap(find.text('보내기'));
    await tester.tap(find.text('보내기'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();
    expect(find.text('4건'), findsOneWidget);
    expect(find.text('의견을 보냈어요'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    await tap('내 문의');
    expect(
      tester.getTopLeft(find.text('기타')).dy,
      lessThan(tester.getTopLeft(find.text('11월 20일')).dy),
    );
    for (final status in FeedbackStatus.values) {
      expect(find.text(status.label), findsWidgets);
    }
    await tap('기타');
    expect(find.text('Reply 팀 답변'), findsNothing);
    expect(find.text('기타'), findsOneWidget);
    await back();
    await tap('11월 12일');
    expect(find.text('Reply 팀 답변'), findsOneWidget);
    expect(find.text('11월 13일'), findsOneWidget);
    final cards = tester.widgetList<DecoratedBox>(
      find.ancestor(
        of: find.text('Reply 팀 답변'),
        matching: find.byType(DecoratedBox),
      ),
    );
    expect(
      cards.any(
        (box) =>
            box.decoration is BoxDecoration &&
            (box.decoration as BoxDecoration).borderRadius == ReplyRadius.r14,
      ),
      isTrue,
    );
    await back();
    await back();
    await back();
    expect(find.text('설정'), findsOneWidget);
    await back();
    await tap('홈');
  });

  for (final size in [const Size(320, 568), const Size(390, 844)]) {
    for (final scale in [1.0, 1.5, 2.0]) {
      testWidgets('$size 글자 $scale 배, 스크롤과 키보드 위 전송 버튼', (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = size;
        addTearDown(tester.view.reset);
        final repo = _FlakyRepository(initial: null)..loads = 1;
        for (final screen in <Widget>[
          const CustomerSupportScreen(),
          const MyFeedbackScreen(),
          const FeedbackDetailScreen(feedbackId: '1'),
          for (final type in FeedbackType.values)
            FeedbackFormScreen(key: ValueKey(type), type: type),
        ]) {
          await _mount(tester, screen, scale: scale, repository: repo);
          await tester.pumpAndSettle();
          if (screen is FeedbackFormScreen) {
            final field = find.byType(TextField).last;
            await tester.enterText(find.byType(TextField).first, '제목');
            await tester.ensureVisible(field);
            await tester.enterText(field, '긴 한글 본문 ' * 120);
            tester.view.viewInsets = const FakeViewPadding(bottom: 260);
            await tester.pumpAndSettle();
            expect(
              tester.getBottomRight(find.text('보내기')).dy,
              lessThanOrEqualTo(size.height - 260),
            );
            expect(find.text('보내기').hitTestable(), findsOneWidget);
            expect(
              tester.getSize(find.byType(ReplyButton)).width,
              size.width - 40,
            );
            if (screen.type == FeedbackType.suggestion) {
              expect(tester.testTextInput.isVisible, isTrue);
              await tester.tap(find.text('보내기'));
              await tester.pumpAndSettle();
              expect(repo.attempts, 1);
              expect(find.text('보내지 못했어요. 다시 시도해 주세요'), findsOneWidget);
              expect(find.text('긴 한글 본문 ' * 120), findsOneWidget);
            }
            tester.view.resetViewInsets();
            await tester.pumpAndSettle();
          }
          expect(tester.takeException(), isNull);
        }
      });
    }
  }
}
