import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reply/app/reply_app.dart';
import 'package:reply/data/repositories/auth_repository.dart';
import 'package:reply/data/repositories/phrase_repository.dart';
import 'package:reply/ui/core/reply_feedback.dart';
import 'package:reply/ui/core/reply_icon.dart';
import 'package:reply/ui/core/reply_tokens.dart';
import 'package:reply/ui/my/my_screen.dart';
import 'package:reply/ui/onboarding/splash_screen.dart';
import 'package:reply/ui/settings/legal_document_screen.dart';
import 'package:reply/ui/settings/notification_settings_screen.dart';
import 'package:reply/ui/settings/settings_screen.dart';
import 'package:reply/ui/store/view_models/notice_board_view_model.dart';
import 'package:reply/ui/store/view_models/store_profile_view_model.dart';
import 'package:reply/ui/store/views/store_profile_photo.dart';
import 'package:reply/ui/store/views/store_profile_screen.dart';
import 'package:reply/ui/usage/view_models/usage_view_model.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

import '../../auth_support.dart';
import '../../mock_repositories.dart';
import '../template/phrase_test_support.dart';

void main() {
  testWidgets('마이에서 금지어를 저장하고 다시 열면 변경한 목록이 보인다', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: mockStoreData(),
        child: const ReplyApp(initialLocation: '/'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('마이'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('금지어 설정'));
    await tester.pumpAndSettle();
    expect(find.byType(MyScreen), findsNothing);
    await tester.enterText(find.byType(TextField), '최저가');
    await tester.pumpAndSettle();
    await tester.tap(find.text('확인'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('저장'));
    await tester.pumpAndSettle();
    expect(find.byType(MyScreen), findsOneWidget);
    await tester.tap(find.text('금지어 설정'));
    await tester.pumpAndSettle();
    expect(find.text('최저가'), findsOneWidget);
    await tester.tap(find.byTooltip('뒤로가기'));
    await tester.pumpAndSettle();
    expect(find.byType(MyScreen), findsOneWidget);
    await tester.tap(find.text('홈'));
    await tester.pumpAndSettle();
  });

  testWidgets('마이에서 설정과 알림 설정을 열고 설정값을 유지한다', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: mockStoreData(),
        child: const ReplyApp(initialLocation: '/'),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('마이'));
    await tester.pumpAndSettle();
    expect(find.byType(MyScreen), findsOneWidget);
    final avatar = find.byType(StoreProfilePhoto);
    expect(tester.getSize(avatar), const Size.square(72));
    expect(find.text('메뉴 및 서비스'), findsOneWidget);
    await tester.tap(avatar);
    await tester.pumpAndSettle();
    expect(find.byType(StoreProfileScreen), findsOneWidget);
    await tester.tap(find.byTooltip('뒤로가기'));
    await tester.pumpAndSettle();
    final editProfile = tester.widget<TextButton>(
      find.widgetWithText(TextButton, '가게 프로필 수정'),
    );
    expect(
      editProfile.style?.foregroundColor?.resolve({WidgetState.disabled}),
      ReplyColors.black,
    );
    for (final (file, size) in [
      ('my_menu', 40.0),
      ('my_rewards', 34.0),
      ('my_blocked_words', 36.0),
    ]) {
      final icon = find.byWidgetPredicate(
        (widget) =>
            widget is Image &&
            widget.image is AssetImage &&
            (widget.image as AssetImage).assetName == 'assets/ui/$file.png',
      );
      expect(tester.getSize(icon), Size.square(size));
    }
    final toneRow = find.widgetWithText(ListTile, '생성 말투 관리');
    final arrow = find.descendant(
      of: toneRow,
      matching: find.byType(ReplyIcon),
    );
    expect(
      tester.getTopLeft(arrow).dx - tester.getTopRight(find.text('친근함')).dx,
      ReplySpacing.s8,
    );
    expect(tester.getSize(toneRow).height, 56);
    await tester.tap(find.byTooltip('설정'));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsOneWidget);
    expect(
      tester.getSize(find.widgetWithText(ListTile, '키보드 설정 가이드')).height,
      76,
    );
    expect(tester.getSize(find.widgetWithText(ListTile, '알림 설정')).height, 56);
    final email = tester.widget<Text>(find.text('reply.cafe@example.com'));
    expect(
      email.style,
      ReplyTextStyles.caption.copyWith(color: ReplyColors.gray400),
    );
    final provider = tester.widget<Text>(find.text('Kakao'));
    expect(
      provider.style,
      ReplyTextStyles.bodyS.copyWith(color: ReplyColors.gray600),
    );
    await tester.tap(find.text('알림 설정'));
    await tester.pumpAndSettle();
    expect(find.byType(NotificationSettingsScreen), findsOneWidget);

    SwitchListTile setting(String label) =>
        tester.widget(find.widgetWithText(SwitchListTile, label));

    for (final (label, height) in [('전체 알림', 56.0), ('서비스 공지', 72.0)]) {
      expect(
        tester.getSize(find.widgetWithText(SwitchListTile, label)).height,
        height,
      );
    }
    expect(setting('서비스 공지').value, isFalse);
    await tester.tap(find.text('전체 알림'));
    await tester.pumpAndSettle();
    expect(setting('서비스 공지').value, isFalse);
    expect(setting('서비스 공지').onChanged, isNull);
    // 다시 켜면 꺼 두었던 알림까지 모두 켜진다.
    await tester.tap(find.text('전체 알림'));
    await tester.pumpAndSettle();
    for (final label in ['크레딧', '서비스 공지', '월간 리포트']) {
      expect(setting(label).value, isTrue, reason: label);
    }

    await tester.tap(find.byTooltip('뒤로가기'));
    await tester.pumpAndSettle();
    expect(find.byType(SettingsScreen), findsOneWidget);
    await tester.tap(find.text('알림 설정'));
    await tester.pumpAndSettle();
    expect(setting('서비스 공지').value, isTrue);
    await tester.tap(find.byTooltip('뒤로가기'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('뒤로가기'));
    await tester.pumpAndSettle();
    expect(find.byType(MyScreen), findsOneWidget);
    await tester.tap(find.text('홈'));
    await tester.pumpAndSettle();
  });

  testWidgets('키보드 진동은 처음에 켜져 있고 바꾼 값을 기억한다', (tester) async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    addTearDown(() => SharedPreferencesAsyncPlatform.instance = null);
    final row = find.widgetWithText(SwitchListTile, '키보드 진동');
    for (final expected in [true, false]) {
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        const ProviderScope(child: ReplyApp(initialLocation: '/my/settings')),
      );
      await tester.pumpAndSettle();
      expect(tester.widget<SwitchListTile>(row).value, expected);
      expect(tester.getSize(row).height, 56);
      if (expected) await tester.tap(row);
      await tester.pumpAndSettle();
    }
  });

  testWidgets('설정의 두 약관 화면에 Figma 미리보기 본문을 표시한다', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: mockStoreData(),
        child: const ReplyApp(initialLocation: '/'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('마이'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('설정'));
    await tester.pumpAndSettle();

    for (final (title, heading) in [
      ('이용약관', '제1조 (목적)'),
      ('개인정보 처리방침', '수집하는 정보'),
    ]) {
      final entry = find.widgetWithText(ListTile, title);
      await tester.scrollUntilVisible(entry, 140);
      await tester.pumpAndSettle();
      await tester.tap(entry);
      await tester.pumpAndSettle();

      final screen = tester.widget<LegalDocumentScreen>(
        find.byType(LegalDocumentScreen),
      );
      expect(screen.title, title);
      expect(screen.sections, hasLength(4));
      expect(find.text(heading), findsOneWidget);
      expect(find.text('시행일 2026년 11월 1일'), findsOneWidget);

      await tester.tap(find.byTooltip('뒤로가기'));
      await tester.pumpAndSettle();
      expect(find.byType(SettingsScreen), findsOneWidget);
    }

    await tester.tap(find.byTooltip('뒤로가기'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('홈'));
    await tester.pumpAndSettle();
  });

  testWidgets('작은 화면에서 문서 본문과 시행일을 스크롤해 읽는다', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await tester.pumpWidget(
      MaterialApp(
        home: LegalDocumentScreen(
          title: '이용약관',
          onBack: () {},
          sections: [
            for (var i = 1; i <= 8; i++)
              LegalSection(
                heading: '테스트 제목 $i',
                body: '스크롤을 확인하기 위한 예시 본문. ' * 5,
              ),
          ],
          effectiveDateLabel: '테스트 시행일',
        ),
      ),
    );
    await tester.pumpAndSettle();

    final scrollable = find
        .descendant(
          of: find.byType(ListView),
          matching: find.byType(Scrollable),
        )
        .first;
    final effectiveDate = find.text('테스트 시행일');
    await tester.scrollUntilVisible(effectiveDate, 360, scrollable: scrollable);
    await tester.drag(scrollable, const Offset(0, -280));
    await tester.pumpAndSettle();
    expect(effectiveDate.hitTestable(), findsOneWidget);
    expect(find.text('아직 공개된 문서가 없습니다.'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('계정 확인 팝업의 기본 버튼 색을 유지하고 확인 시 온보딩으로 간다', (tester) async {
    final auth = FakeAuthRepository();
    Future<void> openMy() async {
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          // 기기에 저장을 마쳐야 온보딩으로 간다.
          overrides: [
            authRepositoryProvider.overrideWithValue(auth),
            phraseRepositoryProvider.overrideWithValue(FakePhraseRepository()),
            ...mockStoreData(),
          ],
          child: const ReplyApp(initialLocation: '/my'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView), const Offset(0, -500));
      await tester.pumpAndSettle();
    }

    await openMy();
    final dialog = find.byType(ReplyDialog);
    final logout = find.text('로그아웃');
    final withdrawal = find.text('회원 탈퇴');
    final divider = find.byType(VerticalDivider);
    expect(tester.getSize(divider), const Size(1, 12));
    expect(tester.getCenter(logout).dx, lessThan(tester.getCenter(divider).dx));
    expect(
      tester.getCenter(divider).dx,
      lessThan(tester.getCenter(withdrawal).dx),
    );
    for (final (label, title, destructive) in [
      ('로그아웃', '로그아웃할까요?', false),
      ('회원 탈퇴', '정말 탈퇴할까요?', true),
    ]) {
      await openMy();
      final entry = find.widgetWithText(TextButton, label).hitTestable();
      expect(entry, findsOneWidget);
      await tester.tap(entry);
      await tester.pumpAndSettle();

      final confirmation = tester.widget<ReplyDialog>(dialog);
      expect(confirmation.title, title);
      expect(confirmation.destructive, destructive);
      final confirm = find.descendant(
        of: dialog,
        matching: find.widgetWithText(TextButton, confirmation.confirmLabel),
      );
      final button = tester.widget<TextButton>(confirm);
      expect(button.onPressed, isNotNull);
      expect(
        button.style?.backgroundColor?.resolve({}),
        destructive ? ReplyColors.error : ReplyColors.black,
      );
      expect(find.textContaining('계정 연동 후'), findsNothing);
      await tester.tap(confirm);
      await tester.pumpAndSettle();
      expect(dialog, findsNothing);
      expect(find.byType(MyScreen), findsNothing);
      expect(find.byType(SplashScreen), findsOneWidget);
    }
    expect(auth.logouts, 2);
  });

  testWidgets('말투 선택 후 마이 요약과 탭 재진입 시 선택값이 일치한다', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: mockStoreData(),
        child: const ReplyApp(initialLocation: '/'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('마이'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('생성 말투 관리'));
    await tester.pumpAndSettle();
    expect(find.text('말투 관리'), findsOneWidget);
    await tester.tap(find.text('정중함'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('뒤로가기'));
    await tester.pumpAndSettle();
    expect(find.text('정중함'), findsOneWidget);
    await tester.tap(find.text('홈'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('마이'));
    await tester.pumpAndSettle();
    expect(find.text('정중함'), findsOneWidget);
    await tester.tap(find.text('홈'));
    await tester.pumpAndSettle();
  });

  testWidgets('작은 마이 화면에서 기능 담당자의 진입 동작을 실행한다', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    final opened = <MyDestination>[];
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: MyScreen(
              onSettings: () {},
              historySummary: '8건',
              destinations: {
                MyDestination.report: () => opened.add(MyDestination.report),
                MyDestination.history: () => opened.add(MyDestination.history),
              },
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final report = find.text('월별 리포트');
    final history = find.text('답글 내역');
    await tester.scrollUntilVisible(report, 160);
    await tester.ensureVisible(history);
    await tester.pumpAndSettle();
    expect(find.text('8건'), findsOneWidget);
    await tester.tap(history);
    await tester.ensureVisible(report);
    await tester.pumpAndSettle();
    await tester.tap(report);

    expect(opened, [MyDestination.history, MyDestination.report]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('로그아웃하고 다시 로그인하면 앞 회원의 정보를 보여 주지 않는다', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...mockStoreData(),
          authRepositoryProvider.overrideWithValue(FakeAuthRepository()),
          phraseRepositoryProvider.overrideWithValue(FakePhraseRepository()),
        ],
        child: const ReplyApp(initialLocation: '/'),
      ),
    );
    await tester.pumpAndSettle();
    final container = ProviderScope.containerOf(
      tester.element(find.byType(ReplyApp)),
    );
    List<bool> remembered() => [
      container.read(savedStoreProfileProvider.exists),
      container.read(noticeBoardViewModelProvider.exists),
      container.read(usageViewModelProvider.exists),
    ];
    expect(remembered(), [true, true, true]);
    await tester.tap(find.text('마이'));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView), const Offset(0, -500));
    await tester.pumpAndSettle();
    await tester.tap(find.text('로그아웃'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(ReplyDialog),
        matching: find.text('로그아웃'),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(SplashScreen), findsOneWidget);
    expect(remembered(), [false, false, false]);
    await tester.pump(const Duration(seconds: 10));
  });
}
