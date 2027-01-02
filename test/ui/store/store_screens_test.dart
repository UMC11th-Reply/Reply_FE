import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reply/app/reply_app.dart';
import 'package:reply/data/repositories/store_repository.dart';
import 'package:reply/data/services/profile_photo_picker.dart';
import 'package:reply/domain/models/store_info.dart';
import 'package:reply/ui/core/reply_buttons.dart';
import 'package:reply/ui/core/reply_feedback.dart';
import 'package:reply/ui/core/reply_inputs.dart';
import 'package:reply/ui/core/reply_theme.dart';
import 'package:reply/ui/my/my_screen.dart';
import 'package:reply/ui/onboarding/views/onboarding_store_screen.dart';
import 'package:reply/ui/store/view_models/store_menu_view_model.dart';
import 'package:reply/ui/store/view_models/store_profile_view_model.dart';
import 'package:reply/ui/store/views/banned_words_screen.dart';
import 'package:reply/ui/store/views/reward_policy_screen.dart';
import 'package:reply/ui/store/views/store_menu_screen.dart';
import 'package:reply/ui/store/views/store_profile_photo.dart';
import 'package:reply/ui/store/views/store_profile_screen.dart';

import '../../mock_repositories.dart';
import '../core/widget_support.dart';

final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
);

class _FakeStoreRepository extends MockStoreRepository {
  bool failFetch = false;
  bool failSave = false;
  int saveCount = 0;

  @override
  Future<StoreProfile> fetchProfile() {
    if (failFetch) throw Exception('불러오기 실패');
    return super.fetchProfile();
  }

  @override
  Future<void> saveProfile(StoreProfile profile) async {
    saveCount++;
    await Future<void>.delayed(const Duration(milliseconds: 100));
    if (failSave) throw Exception('저장 실패');
    await super.saveProfile(profile);
  }
}

Future<void> _open(
  WidgetTester tester,
  Widget screen,
  StoreRepository repository,
) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [storeRepositoryProvider.overrideWithValue(repository)],
      child: MaterialApp(
        theme: buildReplyTheme(),
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute<void>(builder: (_) => screen),
              ),
              child: const Text('열기'),
            ),
          ),
        ),
      ),
    ),
  );
  await _reopen(tester);
}

Future<void> _reopen(WidgetTester tester) async {
  await tester.tap(find.text('열기'));
  await tester.pumpAndSettle();
}

ReplyButton _button(WidgetTester tester, String label) => tester
    .widgetList<ReplyButton>(find.byType(ReplyButton))
    .singleWhere((button) => button.label == label);

bool _selected(WidgetTester tester, String label) => tester
    .widget<ReplySelectChip>(find.widgetWithText(ReplySelectChip, label))
    .selected;

void main() {
  setUpAll(loadFont);

  late _FakeStoreRepository repository;
  setUp(() => repository = _FakeStoreRepository());

  group('가게 프로필', () {
    testWidgets('업종은 하나만, 앱은 여러 개 고르고 저장한 값을 다시 보여 준다', (tester) async {
      await _open(tester, const StoreProfileScreen(), repository);
      await tester.enterText(find.byType(TextField), '  새 가게 ');
      await tester.tap(find.text('음식점'));
      await tester.ensureVisible(find.text('요기요'));
      await tester.tap(find.text('요기요'));
      await tester.pump();
      expect(_selected(tester, '음식점'), isTrue);
      expect(_selected(tester, '카페, 디저트'), isFalse);
      expect(_selected(tester, '배민'), isTrue);
      expect(_selected(tester, '요기요'), isTrue);

      await tester.tap(find.text('저장'));
      await tester.pumpAndSettle();
      expect(find.byType(StoreProfileScreen), findsNothing);
      expect(find.text('저장했어요'), findsOneWidget);

      await _reopen(tester);
      expect(find.text('새 가게'), findsOneWidget);
      expect(_selected(tester, '음식점'), isTrue);
    });

    testWidgets('가게 이름이 비어 있으면 저장할 수 없다', (tester) async {
      await _open(tester, const StoreProfileScreen(), repository);
      expect(_button(tester, '저장').onPressed, isNotNull);
      await tester.enterText(find.byType(TextField), '   ');
      await tester.pump();
      expect(_button(tester, '저장').onPressed, isNull);
    });

    testWidgets('저장 중에는 다시 누를 수 없고 실패하면 입력을 남긴다', (tester) async {
      repository.failSave = true;
      await _open(tester, const StoreProfileScreen(), repository);
      await tester.enterText(find.byType(TextField), '새 가게');
      await tester.pump();
      await tester.tap(find.text('저장'));
      await tester.pump();
      expect(_button(tester, '저장').onPressed, isNull);
      await tester.tap(find.byType(TextField), warnIfMissed: false);
      await tester.tap(find.text('음식점'), warnIfMissed: false);
      await tester.pump();
      expect(tester.testTextInput.hasAnyClients, isFalse);
      expect(_selected(tester, '음식점'), isFalse);
      await tester.pumpAndSettle();
      expect(repository.saveCount, 1);
      expect(find.textContaining('저장하지 못했어요'), findsOneWidget);
      expect(find.text('새 가게'), findsOneWidget);
    });

    testWidgets('불러오지 못하면 다시 시도할 수 있다', (tester) async {
      repository.failFetch = true;
      await _open(tester, const StoreProfileScreen(), repository);
      expect(find.text('저장'), findsNothing);
      final container = ProviderScope.containerOf(
        tester.element(find.byType(StoreProfileScreen)),
      );
      final name = container.listen(savedStoreProfileProvider, (_, _) {});
      await tester.pumpAndSettle();
      expect(name.read().hasError, isTrue);
      repository.failFetch = false;
      await tester.tap(find.text('다시 시도'));
      await tester.pump();
      expect(find.text('다시 시도'), findsNothing);
      await tester.pumpAndSettle();
      expect(find.text('리플리 카페'), findsOneWidget);
      expect(name.read().value?.name, '리플리 카페', reason: '홈과 마이의 이름도 다시 불러온다');
    });

    testWidgets('저장하지 않고 나갈 때 확인한다', (tester) async {
      await _open(tester, const StoreProfileScreen(), repository);
      await tester.tap(find.text('음식점'));
      await tester.pump();
      await tester.tap(find.byTooltip('뒤로가기'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('계속 수정하기'));
      await tester.pumpAndSettle();
      expect(find.byType(StoreProfileScreen), findsOneWidget);
      await tester.tap(find.byTooltip('뒤로가기'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('나가기'));
      await tester.pumpAndSettle();
      expect(find.byType(StoreProfileScreen), findsNothing);
      await _reopen(tester);
      expect(_selected(tester, '카페, 디저트'), isTrue);
    });
  });

  group('가게 사진', () {
    Object? picked;
    setUp(() => picked = null);

    Future<void> open(WidgetTester tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            storeRepositoryProvider.overrideWithValue(repository),
            profilePhotoPickerProvider.overrideWithValue(() async {
              if (picked case final Exception error) throw error;
              return picked as Uint8List?;
            }),
          ],
          child: MaterialApp(
            theme: buildReplyTheme(),
            home: Builder(
              builder: (context) => Scaffold(
                body: Column(
                  children: [
                    TextButton(
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => const StoreProfileScreen(),
                        ),
                      ),
                      child: const Text('열기'),
                    ),
                    Expanded(child: MyScreen(onSettings: () {})),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await _reopen(tester);
    }

    StoreProfilePhoto photo(WidgetTester tester) =>
        tester.widget(find.byType(StoreProfilePhoto));
    Uint8List shown(WidgetTester tester) =>
        (photo(tester).photo! as PickedStorePhoto).bytes;

    testWidgets('사진이 없으면 고른 업종의 아이콘을 보여 준다', (tester) async {
      await open(tester);
      expect(photo(tester).category, StoreCategory.cafe);
      await tester.tap(find.text('지우기'));
      await tester.pump();
      expect(photo(tester).photo, isNull, reason: '사진이 없으면 그대로다');
      await tester.tap(find.text('헤어'));
      await tester.pump();
      expect(photo(tester).category, StoreCategory.hair);
      for (final name in [
        'reply',
        for (final category in StoreCategory.values) category.name,
      ]) {
        await rootBundle.load('assets/ui/store_$name.png');
      }
    });

    testWidgets('사진을 올려 저장하면 마이에도 보이고, 지우면 업종 아이콘으로 돌아간다', (tester) async {
      await open(tester);
      picked = _png;
      await tester.tap(find.text('사진 올리기'));
      await tester.pumpAndSettle();
      expect(shown(tester), same(_png));
      expect((await repository.fetchProfile()).photo, isNull, reason: '저장 전');
      await tester.tap(find.text('저장'));
      await tester.pumpAndSettle();
      expect(find.byType(StoreProfileScreen), findsNothing);
      expect(shown(tester), same(_png));

      // 저장했다는 토스트가 [저장]을 가리지 않을 때까지 기다린다.
      await tester.pumpAndSettle(const Duration(seconds: 5));
      await _reopen(tester);
      await tester.tap(find.text('지우기'));
      await tester.pump();
      expect(photo(tester).photo, isNull);
      await tester.tap(find.text('저장'));
      await tester.pumpAndSettle();
      expect(find.byType(StoreProfileScreen), findsNothing);
      expect(photo(tester).photo, isNull);
      expect(photo(tester).category, StoreCategory.cafe);
    });

    testWidgets('고르지 않고 닫으면 그대로 두고, 맞지 않는 사진은 토스트로 알린다', (tester) async {
      await open(tester);
      await tester.tap(find.text('사진 올리기'));
      await tester.pumpAndSettle();
      expect(photo(tester).photo, isNull);
      expect(find.byType(SnackBar), findsNothing);
      picked = const UnsupportedPhotoException();
      await tester.tap(find.text('사진 올리기'));
      await tester.pumpAndSettle();
      expect(find.textContaining('10MB까지 올릴 수 있어요'), findsOneWidget);
      expect(photo(tester).photo, isNull);
    });

    test('JPG, PNG, HEIC만 받는다', () {
      Uint8List bytes(List<int> value) => Uint8List.fromList(value);
      expect(isSupportedPhoto(_png), isTrue);
      expect(isSupportedPhoto(bytes([0xFF, 0xD8, 0xFF, 0xE0])), isTrue);
      expect(
        isSupportedPhoto(bytes([0, 0, 0, 24, ...'ftypheic'.codeUnits])),
        isTrue,
      );
      expect(isSupportedPhoto(bytes('GIF89a'.codeUnits)), isFalse);
      expect(
        isSupportedPhoto(bytes([0, 0, 0, 24, ...'ftypmp42'.codeUnits])),
        isFalse,
      );
      expect(isSupportedPhoto(Uint8List(0)), isFalse);
    });
  });

  group('업종별 리뷰 앱', () {
    List<String> apps(StoreCategory category) => [
      for (final app in category.reviewApps) app.label,
    ];

    test('업종에 맞는 앱만 정해진 순서로 보여 준다', () {
      const maps = ['네이버 플레이스', '카카오맵', '구글 지도'];
      const delivery = ['배민', '쿠팡이츠', '요기요', '땡겨요'];
      for (final category in [
        StoreCategory.restaurant,
        StoreCategory.cafe,
        StoreCategory.pub,
      ]) {
        expect(apps(category), [...maps, ...delivery, '기타']);
      }
      expect(apps(StoreCategory.lodging), [...maps, '야놀자(NOL)', '여기어때', '기타']);
      expect(apps(StoreCategory.shopping), [...maps, '스마트스토어', '기타']);
      expect(apps(StoreCategory.hair), [...maps, '기타']);
      expect(StoreCategory.etc.reviewApps, ReviewApp.values);
      expect(StoreCategory.values, hasLength(12));
      expect(ReviewApp.values, hasLength(11));
    });

    testWidgets('업종을 고르기 전에는 숨기고, 바꾸면 없는 앱만 선택을 푼다', (tester) async {
      await _open(tester, OnboardingStoreScreen(onFinished: () {}), repository);
      expect(find.text('리뷰 받는 앱'), findsNothing);
      Future<void> tap(String label) async {
        await tester.ensureVisible(find.text(label));
        await tester.tap(find.text(label));
        await tester.pump();
      }

      await tap('음식점');
      await tap('배민');
      await tap('카카오맵');
      await tap('숙박');
      expect(find.text('배민'), findsNothing);
      expect(_selected(tester, '카카오맵'), isTrue);
      await tap('음식점');
      expect(_selected(tester, '배민'), isFalse);
    });
  });

  testWidgets('가게 이름은 20자까지만 입력된다', (tester) async {
    await _open(tester, const StoreProfileScreen(), repository);
    await tester.enterText(find.byType(TextField), '가' * 25);
    await tester.pump();
    expect(find.text('20/20'), findsOneWidget);
  });

  testWidgets('보상 정책은 50자, 연락처는 숫자와 하이픈 14자까지만 입력된다', (tester) async {
    await _open(tester, const RewardPolicyScreen(), repository);
    await tester.enterText(find.byType(TextField).first, '가' * 60);
    await tester.enterText(find.byType(TextField).last, '전화 0507-1234-56789');
    await tester.pump();
    expect(find.text('50/50'), findsOneWidget);
    expect(find.text('0507-1234-5678'), findsOneWidget);
    expect(find.text('14/14'), findsNothing);
  });

  testWidgets('연락처는 숫자 키보드로 받고 하이픈을 자동으로 넣는다', (tester) async {
    await _open(tester, const RewardPolicyScreen(), repository);
    final field = find.byType(TextField).last;
    expect(tester.widget<TextField>(field).keyboardType, TextInputType.number);
    for (final (input, expected) in [
      ('031', '031'),
      ('0311', '031-1'),
      ('0311234567', '031-123-4567'),
      ('01012345678', '010-1234-5678'),
      ('021234567', '02-123-4567'),
      ('0212345678', '02-1234-5678'),
      ('05071234567', '0507-123-4567'),
      ('050712345678', '0507-1234-5678'),
      ('15881234', '1588-1234'),
      ('1650-555-1234', '16505551234'),
      ('031-', '031'),
      ('', ''),
    ]) {
      await tester.enterText(field, input);
      expect(tester.widget<TextField>(field).controller!.text, expected);
    }
  });

  testWidgets('연락처 가운데를 지워도 커서가 그 자리에 남는다', (tester) async {
    await _open(tester, const RewardPolicyScreen(), repository);
    final field = find.byType(TextField).last;
    await tester.enterText(field, '0311234567');
    // 하이픈 뒤에서 지우면 하이픈은 남고 커서만 앞으로 간다.
    tester.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: '031123-4567',
        selection: TextSelection.collapsed(offset: 3),
      ),
    );
    await tester.pump();
    final controller = tester.widget<TextField>(field).controller!;
    expect(controller.text, '031-123-4567');
    expect(controller.selection.baseOffset, 3);

    await tester.enterText(field, '01012345678');
    tester.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: '0109-1234-5678',
        selection: TextSelection.collapsed(offset: 4),
      ),
    );
    await tester.pump();
    expect(controller.text, '010-1234-5678', reason: '끝 숫자가 밀려나지 않는다');

    // 하이픈만 골라 숫자로 바꿔도 마찬가지다.
    tester.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: '010-1234-5678',
        selection: TextSelection(baseOffset: 3, extentOffset: 4),
      ),
    );
    await tester.pump();
    tester.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: '01091234-5678',
        selection: TextSelection.collapsed(offset: 4),
      ),
    );
    await tester.pump();
    expect(controller.text, '010-1234-5678');
  });

  testWidgets('지역 번호가 02로 바뀌어도 연락처의 끝 숫자가 밀려나지 않는다', (tester) async {
    await _open(tester, const RewardPolicyScreen(), repository);
    final field = find.byType(TextField).last;
    await tester.enterText(field, '03112345678');
    final controller = tester.widget<TextField>(field).controller!;
    Future<void> edit(String text, int cursor) async {
      tester.testTextInput.updateEditingValue(
        TextEditingValue(
          text: text,
          selection: TextSelection.collapsed(offset: cursor),
        ),
      );
      await tester.pump();
    }

    await edit('0231-1234-5678', 2);
    expect(controller.text, '031-1234-5678');

    // 지우는 것은 막지 않는다.
    await edit('01-1234-5678', 1);
    expect(controller.text, '011-234-5678');
  });

  testWidgets('하이픈 없이 저장된 연락처도 끝 숫자가 밀려나지 않는다', (tester) async {
    await repository.saveRewardPolicy(
      const RewardPolicy(contact: '01012345678'),
    );
    await _open(tester, const RewardPolicyScreen(), repository);
    final field = find.byType(TextField).last;
    await tester.showKeyboard(field);
    tester.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: '010912345678',
        selection: TextSelection.collapsed(offset: 4),
      ),
    );
    await tester.pump();
    expect(tester.widget<TextField>(field).controller!.text, '01012345678');
  });

  group('메뉴 및 서비스 등록', () {
    testWidgets('50개가 되면 입력을 막고, 하나 지우면 다시 추가할 수 있다', (tester) async {
      await repository.saveMenus([for (var i = 0; i < 49; i++) '메뉴$i']);
      await _open(tester, const StoreMenuScreen(), repository);
      await tester.enterText(find.byType(TextField), '유자차');
      await tester.pump();
      await tester.tap(find.text('확인'));
      await tester.pumpAndSettle();
      expect(find.text('50/50'), findsOneWidget);
      expect(find.text('더 추가할 수 없어요'), findsOneWidget);
      expect(find.textContaining('최대 50개까지'), findsOneWidget);
      expect(tester.widget<TextField>(find.byType(TextField)).enabled, isFalse);
      expect(tester.testTextInput.hasAnyClients, isFalse);
      await tester.tap(find.byTooltip('메뉴0 삭제'));
      await tester.pump();
      expect(tester.widget<TextField>(find.byType(TextField)).enabled, isTrue);
      expect(find.text('49/50'), findsOneWidget);
    });

    testWidgets('50개일 때 입력칸을 누르면 토스트로 다시 알린다', (tester) async {
      await repository.saveMenus([for (var i = 0; i < 50; i++) '메뉴$i']);
      await _open(tester, const StoreMenuScreen(), repository);
      expect(find.textContaining('최대 50개까지'), findsNothing);
      expect(
        tester.getSemantics(find.byType(ReplyInputField)),
        isSemantics(label: '더 추가할 수 없어요', isButton: true, hasTapAction: true),
      );
      await tester.tap(find.byType(ReplyInputField));
      await tester.pumpAndSettle();
      expect(find.textContaining('최대 50개까지'), findsOneWidget);
      expect(
        tester.getRect(find.byType(ReplyToast)).bottom,
        lessThan(tester.getRect(find.text('저장')).top),
      );
      await tester.pumpAndSettle(const Duration(seconds: 3));
      expect(find.textContaining('최대 50개까지'), findsNothing);
    });

    Future<void> add(WidgetTester tester, String name) async {
      await tester.enterText(find.byType(TextField), name);
      await tester.pump();
      await tester.tap(find.text('확인'));
      await tester.pump();
    }

    testWidgets('추가하고 지우면 개수가 바뀌고 저장한 목록이 남는다', (tester) async {
      await _open(tester, const StoreMenuScreen(), repository);
      expect(find.text('5/50'), findsOneWidget);
      await add(tester, '유자차');
      expect(find.text('6/50'), findsOneWidget);
      await tester.tap(find.byTooltip('크로플 삭제'));
      await tester.pump();
      expect(find.text('5/50'), findsOneWidget);
      await tester.tap(find.text('저장'));
      await tester.pumpAndSettle();
      await _reopen(tester);
      expect(find.text('유자차'), findsOneWidget);
      expect(find.text('크로플'), findsNothing);
    });

    testWidgets('이미 있는 메뉴와 빈칸, 20자 초과는 추가되지 않는다', (tester) async {
      await _open(tester, const StoreMenuScreen(), repository);
      await add(tester, ' 크로플 ');
      expect(find.text('이미 등록했어요'), findsOneWidget);
      await add(tester, '   ');
      expect(find.text('이름을 적어 주세요'), findsOneWidget);
      expect(find.text('5/50'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '가' * 25);
      await tester.pump();
      expect(find.text('20/20'), findsOneWidget);
    });

    testWidgets('추가하지 않은 메뉴가 입력칸에 있으면 나갈 때 확인한다', (tester) async {
      await _open(tester, const StoreMenuScreen(), repository);
      await tester.enterText(find.byType(TextField), '유자차');
      await tester.pump();
      await tester.tap(find.byTooltip('뒤로가기'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('계속 수정하기'));
      await tester.pumpAndSettle();
      expect(find.text('유자차'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '');
      await tester.pump();
      await tester.tap(find.byTooltip('뒤로가기'));
      await tester.pumpAndSettle();
      expect(find.byType(StoreMenuScreen), findsNothing);
    });

    testWidgets('입력칸에 남은 메뉴도 함께 저장하고, 중복이면 저장하지 않는다', (tester) async {
      await _open(tester, const StoreMenuScreen(), repository);
      await tester.enterText(find.byType(TextField), '크로플');
      await tester.tap(find.text('저장'));
      await tester.pumpAndSettle();
      expect(find.text('이미 등록했어요'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '유자차');
      await tester.tap(find.text('저장'));
      await tester.pumpAndSettle();
      expect(find.byType(StoreMenuScreen), findsNothing);
      expect(await repository.fetchMenus(), contains('유자차'));
    });

    testWidgets('지운 뒤 삭제 취소를 누르면 원래 자리로 돌아온다', (tester) async {
      await repository.saveMenus(['라떼', '크로플', '유자차']);
      await _open(tester, const StoreMenuScreen(), repository);
      await tester.tap(find.byTooltip('라떼 삭제'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('크로플 삭제'));
      await tester.pumpAndSettle();
      expect(
        tester.getRect(find.byType(ReplyToast)).bottom,
        lessThan(tester.getRect(find.text('저장')).top),
      );
      await tester.tap(find.text('삭제 취소'));
      await tester.pumpAndSettle();
      expect(find.text('삭제 취소'), findsNothing);
      expect(find.text('라떼'), findsNothing, reason: '방금 지운 것만 되돌린다');
      expect(
        tester.getTopLeft(find.text('크로플')).dy,
        lessThan(tester.getTopLeft(find.text('유자차')).dy),
      );
      await tester.tap(find.text('저장'));
      await tester.pumpAndSettle();
      expect(await repository.fetchMenus(), ['크로플', '유자차']);
    });

    testWidgets('빠르게 연달아 지우면 마지막에 지운 것만 되돌린다', (tester) async {
      await repository.saveMenus(['라떼', '크로플', '유자차', '쿠키']);
      await _open(tester, const StoreMenuScreen(), repository);
      await tester.tap(find.byTooltip('라떼 삭제'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('크로플 삭제'));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(find.byTooltip('유자차 삭제'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('삭제 취소'));
      await tester.pumpAndSettle();
      expect(find.text('유자차'), findsOneWidget);
      expect(find.text('크로플'), findsNothing);
      expect(find.text('삭제 취소'), findsNothing);
    });

    testWidgets('사라지는 중인 삭제 취소를 눌러도 마지막 삭제 취소가 남는다', (tester) async {
      await repository.saveMenus(['라떼', '크로플', '유자차']);
      await _open(tester, const StoreMenuScreen(), repository);
      await tester.tap(find.byTooltip('라떼 삭제'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('크로플 삭제'));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(find.text('삭제 취소'));
      await tester.pumpAndSettle();
      expect(find.text('라떼'), findsNothing);
      await tester.tap(find.text('삭제 취소'));
      await tester.pumpAndSettle();
      expect(find.text('크로플'), findsOneWidget);
    });

    testWidgets('화면 낭독기를 쓰면 삭제 취소가 저절로 사라지지 않는다', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(accessibleNavigation: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await _open(tester, const StoreMenuScreen(), repository);
      await tester.tap(find.byTooltip('크로플 삭제'));
      await tester.pumpAndSettle();
      await tester.pumpAndSettle(const Duration(seconds: 3));
      expect(find.text('삭제 취소'), findsOneWidget);
      await tester.tap(find.text('저장'));
      await tester.pumpAndSettle();
      expect(find.text('삭제 취소'), findsNothing);
    });

    testWidgets('삭제 취소는 잠시 뒤나 화면을 나갈 때 사라진다', (tester) async {
      await _open(tester, const StoreMenuScreen(), repository);
      await tester.tap(find.byTooltip('크로플 삭제'));
      await tester.pumpAndSettle();
      await tester.pumpAndSettle(const Duration(seconds: 3));
      expect(find.text('삭제 취소'), findsNothing);
      expect(find.text('크로플'), findsNothing);
      await tester.tap(find.byTooltip('아메리카노 삭제'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('저장'));
      await tester.pumpAndSettle();
      expect(find.byType(StoreMenuScreen), findsNothing);
      expect(find.text('삭제 취소'), findsNothing);
    });

    testWidgets('연달아 지우고 바로 저장해도 삭제 취소가 남지 않는다', (tester) async {
      await _open(tester, const StoreMenuScreen(), repository);
      await tester.tap(find.byTooltip('크로플 삭제'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('아메리카노 삭제'));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(find.text('저장'));
      await tester.pumpAndSettle();
      expect(find.byType(StoreMenuScreen), findsNothing);
      expect(find.text('삭제 취소'), findsNothing);
    });

    testWidgets('다시 50개를 채운 뒤 삭제 취소를 누르면 한도를 알린다', (tester) async {
      await repository.saveMenus([for (var i = 0; i < 50; i++) '메뉴$i']);
      await _open(tester, const StoreMenuScreen(), repository);
      await tester.tap(find.byTooltip('메뉴0 삭제'));
      await tester.pump();
      final undo = tester.widget<ReplyToast>(find.byType(ReplyToast));
      final container = ProviderScope.containerOf(
        tester.element(find.byType(StoreMenuScreen)),
      );
      container.read(storeMenuViewModelProvider.notifier).add('유자차');
      undo.onPressed!();
      await tester.pumpAndSettle();
      expect(find.text('50/50'), findsOneWidget);
      expect(find.text('메뉴0'), findsNothing);
      expect(find.textContaining('최대 50개까지'), findsOneWidget);
    });

    testWidgets('모두 지우면 빈 목록 문구를 보여 준다', (tester) async {
      await repository.saveMenus(['크로플']);
      await _open(tester, const StoreMenuScreen(), repository);
      await tester.tap(find.byTooltip('크로플 삭제'));
      await tester.pump();
      expect(find.text('아직 등록한 메뉴 및 서비스가 없어요'), findsOneWidget);
    });
  });

  testWidgets('금지어는 조합 중에 15자를 넘으면 저장할 수 없다', (tester) async {
    await _open(tester, BannedWordsScreen(onBack: () {}), repository);
    await tester.showKeyboard(find.byType(TextField));
    tester.testTextInput.updateEditingValue(
      TextEditingValue(
        text: '❤️${'가' * 14}',
        selection: const TextSelection.collapsed(offset: 16),
        composing: const TextRange(start: 15, end: 16),
      ),
    );
    await tester.pump();
    expect(_button(tester, '저장').onPressed, isNull);
  });

  testWidgets('보상 정책의 줄바꿈은 띄어쓰기로 저장한다', (tester) async {
    await _open(tester, const RewardPolicyScreen(), repository);
    await tester.enterText(find.byType(TextField).first, '첫 줄\n둘째 줄');
    await tester.pump();
    await tester.tap(find.text('저장'));
    await tester.pumpAndSettle();
    expect((await repository.fetchRewardPolicy()).policy, '첫 줄 둘째 줄');
  });

  testWidgets('보상 정책과 연락처를 비워도 저장한다', (tester) async {
    await _open(tester, const RewardPolicyScreen(), repository);
    await tester.enterText(find.byType(TextField).first, '');
    await tester.pump();
    await tester.tap(find.text('저장'));
    await tester.pumpAndSettle();
    expect(find.byType(RewardPolicyScreen), findsNothing);
    expect(await repository.fetchRewardPolicy(), const RewardPolicy());
  });

  group('온보딩 가게 정보', () {
    testWidgets('이름과 업종을 채워야 저장하고 시작한다', (tester) async {
      var finished = 0;
      await _open(
        tester,
        OnboardingStoreScreen(onFinished: () => finished++),
        repository,
      );
      await tester.enterText(find.byType(TextField), '새 가게');
      await tester.pump();
      expect(_button(tester, '저장하고 시작하기').onPressed, isNull);
      await tester.ensureVisible(find.text('숙박'));
      await tester.tap(find.text('숙박'));
      await tester.pump();
      await tester.tap(find.text('저장하고 시작하기'));
      await tester.pumpAndSettle();
      expect(finished, 1);
      expect((await repository.fetchProfile()).category, StoreCategory.lodging);
    });

    testWidgets('업종을 고르기 전에는 로고, 고르면 업종 아이콘을 보여 주고 올린 사진을 함께 저장한다', (
      tester,
    ) async {
      await _open(
        tester,
        ProviderScope(
          overrides: [
            profilePhotoPickerProvider.overrideWithValue(() async => _png),
          ],
          child: OnboardingStoreScreen(onFinished: () {}),
        ),
        repository,
      );
      StoreProfilePhoto photo() =>
          tester.widget(find.byType(StoreProfilePhoto));
      expect((photo().category, photo().photo), (null, null));
      await tester.enterText(find.byType(TextField), '새 가게');
      await tester.ensureVisible(find.text('숙박'));
      await tester.tap(find.text('숙박'));
      await tester.pump();
      expect(photo().category, StoreCategory.lodging);
      await tester.ensureVisible(find.text('사진 올리기'));
      await tester.tap(find.text('사진 올리기'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('저장하고 시작하기'));
      await tester.pumpAndSettle();
      final saved = (await repository.fetchProfile()).photo;
      expect((saved! as PickedStorePhoto).bytes, same(_png));
    });

    testWidgets('건너뛰면 저장하지 않고 넘어간다', (tester) async {
      var finished = 0;
      await _open(
        tester,
        OnboardingStoreScreen(onFinished: () => finished++),
        repository,
      );
      await tester.tap(find.text('건너뛰기'));
      await tester.pumpAndSettle();
      expect(finished, 1);
      expect(repository.saveCount, 0);
    });
  });

  testWidgets('항목 사이는 온보딩이 24, 가게 프로필이 32다', (tester) async {
    double gapAbove(Finder above, String label) =>
        tester.getTopLeft(find.text(label)).dy - tester.getBottomLeft(above).dy;
    final input = find.byType(ReplyInputField);
    final lastChip = find.widgetWithText(ReplySelectChip, '생활서비스');

    await _open(tester, OnboardingStoreScreen(onFinished: () {}), repository);
    await tester.ensureVisible(find.text('음식점'));
    await tester.tap(find.text('음식점'));
    await tester.pump();
    expect(
      tester.getTopLeft(find.byType(StoreProfilePhoto)).dy -
          tester.getBottomLeft(find.textContaining('자연스럽게')).dy,
      28,
    );
    expect(gapAbove(find.byType(StoreProfilePhotoField), '가게 이름'), 24);
    expect(gapAbove(input, '업종'), 24);
    expect(gapAbove(lastChip, '리뷰 받는 앱'), 24);

    await tester.pumpWidget(const SizedBox());
    await _open(tester, const StoreProfileScreen(), repository);
    expect(gapAbove(input, '업종'), 32);
    expect(gapAbove(lastChip, '리뷰 받는 앱'), 32);
  });

  testWidgets('마이에서 가게 정보 화면을 열고 돌아온다', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: mockStoreData(),
        child: const ReplyApp(initialLocation: '/'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('마이'));
    await tester.pumpAndSettle();
    for (final (label, screen) in [
      ('가게 프로필 수정', StoreProfileScreen),
      ('메뉴 및 서비스', StoreMenuScreen),
      ('보상 정책', RewardPolicyScreen),
    ]) {
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      expect(find.byType(screen), findsOneWidget);
      await tester.tap(find.byTooltip('뒤로가기'));
      await tester.pumpAndSettle();
      expect(find.byType(MyScreen), findsOneWidget);
    }
    await tester.tap(find.text('홈'));
    await tester.pumpAndSettle();
  });

  testWidgets('저장한 가게 이름만 마이와 홈에 보인다', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [storeRepositoryProvider.overrideWithValue(repository)],
        child: const ReplyApp(initialLocation: '/'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('리플리 카페 사장님,'), findsOneWidget);
    await tester.tap(find.text('마이'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('가게 프로필 수정'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '버린 이름');
    await tester.pump();
    await tester.tap(find.byTooltip('뒤로가기'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('나가기'));
    await tester.pumpAndSettle();
    expect(find.text('리플리 카페'), findsOneWidget);

    await tester.tap(find.text('가게 프로필 수정'));
    await tester.pumpAndSettle();
    expect(find.text('버린 이름'), findsNothing);
    await tester.enterText(find.byType(TextField), '새 가게');
    await tester.pump();
    await tester.tap(find.text('저장'));
    await tester.pumpAndSettle();
    expect(find.text('새 가게'), findsOneWidget);
    await tester.tap(find.text('홈'));
    await tester.pumpAndSettle();
    expect(find.text('새 가게 사장님,'), findsOneWidget);
  });

  testWidgets('가게 이름을 불러오지 못했으면 앱으로 돌아올 때 다시 불러온다', (tester) async {
    final repository = _FakeStoreRepository()..failFetch = true;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [storeRepositoryProvider.overrideWithValue(repository)],
        child: const ReplyApp(initialLocation: '/'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('사장님,'), findsOneWidget);
    repository.failFetch = false;
    tester.binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text('리플리 카페 사장님,'), findsOneWidget);
  });
}
