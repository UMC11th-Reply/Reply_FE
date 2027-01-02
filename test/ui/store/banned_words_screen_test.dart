import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reply/app/reply_app.dart';
import 'package:reply/data/repositories/banned_words_repository.dart';
import 'package:reply/ui/core/reply_feedback.dart';
import 'package:reply/ui/core/reply_inputs.dart';
import 'package:reply/ui/core/reply_theme.dart';
import 'package:reply/ui/store/view_models/banned_words_view_model.dart';
import 'package:reply/ui/store/views/banned_words_screen.dart';

import '../../mock_repositories.dart';
import '../core/widget_support.dart';

void main() {
  setUpAll(loadFont);

  final field = find.byType(TextField);
  final limit = find.textContaining('최대 50개까지');
  late BannedWordsRepository repository;
  late int exits;

  setUp(() {
    repository = BannedWordsRepository();
    exits = 0;
  });

  Future<void> open(WidgetTester tester, {int? count, double scale = 1}) async {
    if (count != null) {
      repository.save([for (var i = 1; i <= count; i++) '금지어$i']);
    }
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          bannedWordsRepositoryProvider.overrideWithValue(repository),
        ],
        child: MaterialApp(
          theme: buildReplyTheme(),
          home: MediaQuery.withClampedTextScaling(
            minScaleFactor: scale,
            maxScaleFactor: scale,
            child: BannedWordsScreen(onBack: () => exits++),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> submit(
    WidgetTester tester,
    String input, {
    bool save = false,
  }) async {
    await tester.enterText(field, input);
    await tester.pumpAndSettle();
    await tap(tester, find.text(save ? '저장' : '확인'));
  }

  Finder remove(String word) => find.descendant(
    of: find.bySemanticsLabel('$word 삭제'),
    matching: find.byType(InkWell),
  );

  final back = find.byTooltip('뒤로가기');
  final prompt = find.text('저장하지 않고 나갈까요?');

  testWidgets('입력 중 나가기를 취소하면 글이 남고 공백만 남으면 바로 나간다', (tester) async {
    await open(tester);
    await tester.enterText(field, '작성 중');
    await tester.pumpAndSettle();
    await tap(tester, back);
    expect(prompt, findsOneWidget);
    expect(find.text('바꾼 내용은 저장되지 않아요'), findsOneWidget);
    expect(tester.testTextInput.hasAnyClients, isFalse);
    await tap(tester, find.text('계속 수정하기'));
    expect(exits, 0);
    expect(tester.widget<TextField>(field).controller!.text, '작성 중');
    await tester.enterText(field, '   ');
    await tap(tester, back);
    expect(prompt, findsNothing);
    expect(exits, 1);
  });

  testWidgets('추가한 금지어를 다시 지워 저장 상태와 같으면 바로 나간다', (tester) async {
    await open(tester);
    await submit(tester, '무료 교환');
    await tap(tester, remove('무료 교환'));
    await tap(tester, back);
    expect(prompt, findsNothing);
    expect(exits, 1);
  });

  testWidgets('50개 한도 안내 중에도 나가기 확인은 한 번만 표시하고 취소하면 목록을 유지한다', (tester) async {
    await open(tester, count: 49);
    await submit(tester, '무료 교환');
    await tester.tap(back);
    await tester.pumpAndSettle();
    expect(prompt, findsOneWidget);
    expect(limit, findsNothing);
    await tap(tester, find.text('계속 수정하기'));
    expect(find.text('50'), findsOneWidget);
    await tap(tester, find.text('저장'));
    expect(exits, 1);
    expect(repository.words.last, '무료 교환');
    expect(prompt, findsNothing);
  });

  testWidgets('마이에서 저장 후 변경을 버리면 마지막 저장 목록으로 다시 열린다', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: mockStoreData(),
        child: const ReplyApp(initialLocation: '/'),
      ),
    );
    await tester.pumpAndSettle();
    await tap(tester, find.text('마이'));
    await tap(tester, find.text('금지어 설정'));
    await submit(tester, '무료 교환', save: true);
    expect(prompt, findsNothing);
    await tap(tester, find.text('금지어 설정'));
    await tap(tester, remove('무료 교환'));
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(prompt, findsOneWidget);
    await tap(tester, find.text('계속 수정하기'));
    expect(find.text('무료 교환'), findsNothing);
    await submit(tester, '새 단어');
    await tap(tester, back);
    await tap(tester, find.text('나가기'));
    await tap(tester, find.text('금지어 설정'));
    expect(find.text('무료 교환'), findsOneWidget);
    expect(find.text('새 단어'), findsNothing);
    await tap(tester, back);
    expect(prompt, findsNothing);
    expect(find.byType(BannedWordsScreen), findsNothing);
  });

  test('15자와 50개 경계, 공백, 중복을 검사하고 51번째 항목을 차단한다', () {
    repository.save([for (var i = 1; i <= 49; i++) '금지어$i']);
    final container = ProviderContainer.test(
      overrides: [bannedWordsRepositoryProvider.overrideWithValue(repository)],
    );
    final model = container.read(bannedWordsProvider.notifier);
    expect(model.add('  '), BannedWordAddResult.empty);
    expect(model.add('가' * 16), BannedWordAddResult.tooLong);
    expect(model.add(' 금지어1 '), BannedWordAddResult.duplicate);
    expect(model.add('가' * 15), BannedWordAddResult.added);
    expect(model.add('51번째'), BannedWordAddResult.full);
    model.save();
    expect(repository.words, hasLength(50));
    expect(repository.words.last, '가' * 15);
  });

  testWidgets('49개에서 추가하면 50개 안내 후 입력이 막히고, 지우면 다시 추가할 수 있다', (tester) async {
    await open(tester, count: 49);
    await submit(tester, '무료 교환');
    expect(find.text('50'), findsOneWidget);
    expect(find.text('더 추가할 수 없어요'), findsOneWidget);
    expect(find.text('0/15'), findsOneWidget);
    expect(find.text('확인'), findsNothing);
    expect(tester.widget<TextField>(field).enabled, isFalse);
    expect(tester.testTextInput.hasAnyClients, isFalse);
    expect(limit, findsOneWidget);
    await tap(tester, remove('금지어1'));
    expect(limit, findsNothing);
    expect(find.text('49'), findsOneWidget);
    expect(tester.widget<TextField>(field).enabled, isTrue);
    await submit(tester, '재등록', save: true);
    expect(exits, 1);
    expect(repository.words, hasLength(50));
    expect(repository.words, containsAll(['무료 교환', '재등록']));
    expect(repository.words, isNot(contains('금지어1')));
  });

  testWidgets('50개로 다시 열 때 비활성 입력칸을 누르면 안내가 표시되고 그대로 저장할 수 있다', (tester) async {
    await open(tester, count: 50);
    expect(limit, findsNothing);
    await tap(tester, find.byType(ReplyInputField));
    expect(limit, findsOneWidget);
    expect(
      tester.getRect(find.byType(ReplyToast)).bottom,
      lessThan(tester.getRect(find.text('저장')).top),
    );
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(limit, findsNothing);
    await tap(tester, find.byType(ReplyInputField));
    expect(limit, findsOneWidget);
    await tap(tester, find.text('저장'));
    expect(exits, 1);
    expect(repository.words, hasLength(50));
    expect(limit, findsNothing);
  });

  testWidgets('중복이면 확인과 저장 모두 입력을 보존하고 수정하면 안내를 지운다', (tester) async {
    await open(tester);
    await submit(tester, ' 공짜 ');
    expect(find.text('이미 등록했어요'), findsOneWidget);
    expect(tester.widget<TextField>(field).controller!.text, ' 공짜 ');
    await tap(tester, find.text('저장'));
    expect(exits, 0);
    expect(find.text('이미 등록했어요'), findsOneWidget);
    expect(repository.words, hasLength(3));
    await tester.enterText(field, '무료 교환');
    await tester.pumpAndSettle();
    expect(find.text('이미 등록했어요'), findsNothing);
    await tap(tester, find.text('저장'));
    expect(exits, 1);
    expect(repository.words.last, '무료 교환');
  });

  testWidgets('작은 화면에서 큰 글자와 긴 금지어를 표시해도 저장 버튼에 접근할 수 있다', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await open(tester, count: 49, scale: 2);
    await submit(tester, '가' * 15);
    expect(limit, findsOneWidget);
    expect(tester.takeException(), isNull);
    await tap(tester, find.text('저장'));
    expect(exits, 1);
  });
}
