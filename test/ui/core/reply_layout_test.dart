import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reply/app/reply_app.dart';
import 'package:reply/ui/core/reply_buttons.dart';
import 'package:reply/ui/core/reply_card.dart';
import 'package:reply/ui/core/reply_feedback.dart';
import 'package:reply/ui/core/reply_icon.dart';
import 'package:reply/ui/core/reply_inputs.dart';
import 'package:reply/ui/core/reply_navigation.dart';
import 'package:reply/ui/core/reply_rows.dart';
import 'package:reply/ui/core/reply_tokens.dart';
import 'package:reply/ui/my/my_screen.dart';

import 'widget_support.dart';

const longLabel = '글자 크기를 확대한 작은 화면에서 줄바꿈과 가독성을 점검하는 예시입니다.';
const action = ReplyButton.link(label: '전체보기', onPressed: noop);

Widget history({bool urgent = false, bool divider = true}) => ReplyHistoryRow(
  review: longLabel,
  reply: longLabel,
  time: '10분 전',
  urgent: urgent,
  showDivider: divider,
  situationTag: const Text('칭찬', style: ReplyTextStyles.captionBold),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(loadFont);

  testWidgets('기존 홈 카드와 마이 탭 이동을 유지한다', (tester) async {
    await tester.pumpWidget(const ReplyApp());
    await tester.pumpAndSettle();
    expect(find.byType(ReplyCard), findsNWidgets(4));
    await tester.tap(find.text('마이'));
    await tester.pumpAndSettle();
    expect(find.byType(MyScreen), findsOneWidget);
    await tester.tap(find.text('홈'));
    await tester.pumpAndSettle();
  });

  testWidgets('홈·제목·뒤로가기 바와 섹션 액션', (tester) async {
    final events = <String>[];
    await mount(
      tester,
      ReplyAppBar.home(
        onTicket: () => events.add('티켓'),
        onNotification: () => events.add('알림'),
      ),
    );
    expect(tester.getSize(find.byType(ReplyAppBar)).height, 51);
    await tester.tap(find.byTooltip('크레딧'));
    await tester.tap(find.byTooltip('알림'));
    await mount(
      tester,
      ReplyAppBar.title(title: '제목', onSettings: () => events.add('설정')),
    );
    expect(tester.getSize(find.byType(ReplyAppBar)).height, 56);
    await tester.tap(find.byTooltip('설정'));
    await mount(
      tester,
      ReplyTopBar(title: '상세', onBack: () => events.add('이전')),
    );
    expect(tester.getSize(find.byType(ReplyTopBar)).height, 56);
    expect(tester.getCenter(find.text('상세')).dx, 175);
    await tester.tap(find.byTooltip('뒤로가기'));
    expect(events, ['티켓', '알림', '설정', '이전']);
    await mount(tester, const ReplySectionTitle(title: '최근', action: action));
    expect(find.byType(ReplyButton), findsOneWidget);
    await mount(tester, const ReplySectionTitle(title: '최근'));
    expect(find.byType(ReplyButton), findsNothing);
  });

  testWidgets('하단 내비게이션의 선택 표시와 탭 전환 콜백', (tester) async {
    ReplyTab? tapped;
    for (final selected in ReplyTab.values) {
      await mount(
        tester,
        Center(
          child: ReplyBottomNavigation(
            selectedTab: selected,
            onTabSelected: (v) => tapped = v,
          ),
        ),
      );
      expect(
        tester.getSize(find.byType(ReplyBottomNavigation)),
        const Size(210, 74),
      );
      final home = tester.widget<Text>(find.text('홈'));
      expect(
        home.style!.fontWeight,
        selected == ReplyTab.home ? FontWeight.w600 : FontWeight.w400,
      );
      await tester.tap(find.text(selected == ReplyTab.home ? '마이' : '홈'));
      expect(tapped, selected == ReplyTab.home ? ReplyTab.my : ReplyTab.home);
    }
  });

  testWidgets('Dialog 크기와 두 동작, Toast 투명도', (tester) async {
    final calls = <String>[];
    await mount(
      tester,
      ReplyDialog(
        title: '제목',
        description: '설명 한 줄\n두 번째 줄',
        confirmLabel: '확인',
        cancelLabel: '취소',
        onConfirm: () => calls.add('확인'),
        onCancel: () => calls.add('취소'),
      ),
      width: 390,
    );
    final surface = find
        .descendant(of: find.byType(Dialog), matching: find.byType(Material))
        .first;
    expect(tester.getSize(surface), const Size(320, 254));
    await tester.tap(find.text('확인'));
    await tester.tap(find.text('취소'));
    expect(calls, ['확인', '취소']);
    await mount(tester, const Center(child: ReplyToast(message: '완료')));
    expect(tester.getSize(find.byType(ReplyToast)).height, 37);
    expect(
      tester
          .widget<Opacity>(
            find.descendant(
              of: find.byType(ReplyToast),
              matching: find.byType(Opacity),
            ),
          )
          .opacity,
      0.92,
    );
  });

  testWidgets('답글 행은 리뷰 1줄, 답글 2줄 및 긴급·구분선 옵션을 적용한다', (tester) async {
    await mount(tester, history(urgent: true));
    expect(find.text('긴급'), findsOneWidget);
    final row = find.byType(ReplyHistoryRow);
    final line = find.descendant(
      of: row,
      matching: find.byWidgetPredicate(
        (w) => w is Container && w.foregroundDecoration != null,
      ),
    );
    expect(line, findsOneWidget);
    final previews = tester.widgetList<Text>(find.text(longLabel));
    expect(previews.map((t) => t.maxLines), [1, 2]);
    expect(previews.every((t) => t.overflow == TextOverflow.ellipsis), isTrue);
    await mount(tester, history());
    final height = tester.getSize(row).height;
    await mount(tester, history(divider: false));
    expect(tester.getSize(row).height, height);
    expect(line, findsNothing);
    expect(find.text('긴급'), findsNothing);
  });

  testWidgets('한 줄 답글과 22 높이 태그의 원본 행 높이는 83이다', (tester) async {
    await mount(
      tester,
      const ReplyHistoryRow(
        review: '예시',
        reply: '답글',
        time: '방금',
        situationTag: SizedBox(width: 33, height: 22),
      ),
    );
    expect(tester.getSize(find.byType(ReplyHistoryRow)), const Size(350, 83));
  });

  testWidgets('작은 화면에서 키보드가 올라와도 다이얼로그 버튼까지 스크롤한다', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var confirmed = false;
    await mount(
      tester,
      MediaQuery(
        data: const MediaQueryData(
          viewInsets: EdgeInsets.only(bottom: 260),
          textScaler: TextScaler.linear(2),
        ),
        child: ReplyDialog(
          title: '긴 제목',
          description: longLabel,
          confirmLabel: '확인',
          cancelLabel: '취소',
          onConfirm: () => confirmed = true,
          onCancel: noop,
        ),
      ),
    );
    await tester.ensureVisible(find.text('확인'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('확인'));
    expect(confirmed, isTrue);
  });

  testWidgets('통계 행 크기와 증감별 색상', (tester) async {
    for (final (change, color) in [
      (ReplyRankChange.increased, ReplyColors.error),
      (ReplyRankChange.decreased, ReplyColors.success),
      (ReplyRankChange.unchanged, ReplyColors.gray400),
    ]) {
      await mount(
        tester,
        ReplyRankRow(
          rank: 1,
          title: '제목',
          count: '2건',
          change: change,
          changeText: '변화',
          action: action,
        ),
        width: 310,
      );
      expect(tester.widget<Text>(find.text('변화')).style!.color, color);
      expect(tester.getSize(find.byType(ReplyRankRow)).height, 72);
    }
    await mount(
      tester,
      const ReplyCountRow(label: '예시', count: '10건'),
      width: 310,
    );
    expect(tester.getSize(find.byType(ReplyCountRow)).height, 41);
    await mount(
      tester,
      const ReplyMenuReactionRow(menu: '메뉴', good: '9', bad: '2'),
      width: 310,
    );
    expect(tester.getSize(find.byType(ReplyMenuReactionRow)).height, 48);
    await mount(tester, const ReplyReviewQuote(review: '인용', meta: '설명'));
    expect(tester.getSize(find.byType(ReplyReviewQuote)).height, 75);
  });

  for (final scale in [1.0, 1.5, 2.0]) {
    testWidgets('320 너비와 글자 $scale배에서 긴 한글과 입력 영역이 넘치지 않는다', (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final c = TextEditingController(text: '한글');
      addTearDown(c.dispose);
      await mount(
        tester,
        SingleChildScrollView(
          child: Column(
            children: [
              const ReplyIcon(ReplyGlyph.close),
              const ReplyButton.primary(
                label: longLabel,
                onPressed: noop,
                showArrow: true,
              ),
              const ReplySelectChip(
                label: longLabel,
                selected: true,
                onSelected: null,
              ),
              const ReplyTopBar(title: longLabel, onBack: noop),
              const ReplyAppBar.title(title: longLabel, onSettings: noop),
              const ReplySectionTitle(title: longLabel, action: action),
              ReplyBottomNavigation(
                selectedTab: ReplyTab.home,
                onTabSelected: (_) {},
              ),
              history(urgent: true),
              const ReplyCountRow(
                label: longLabel,
                count: '123건',
                showDot: false,
              ),
              const ReplyRankRow(
                rank: 10,
                title: longLabel,
                count: '1,000건',
                change: ReplyRankChange.unchanged,
                changeText: longLabel,
                action: action,
              ),
              const ReplyMenuReactionRow(
                menu: longLabel,
                good: '1,234',
                bad: '123',
              ),
              const ReplyReviewQuote(review: longLabel, meta: longLabel),
              const ReplyToast(message: longLabel),
              ReplyInputField.add(
                controller: c,
                placeholder: longLabel,
                maxLength: 100,
                onConfirm: (_) {},
              ),
            ],
          ),
        ),
        width: 280,
        scale: scale,
      );
      expect(tester.takeException(), isNull);
      await tester.ensureVisible(find.byType(TextField));
      await tester.showKeyboard(find.byType(TextField));
      await tester.pumpAndSettle();
      expect(find.text('확인'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
