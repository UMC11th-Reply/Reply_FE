import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:reply/main.dart' as app;
import 'package:reply/ui/core/reply_buttons.dart';
import 'package:reply/ui/core/reply_card.dart';
import 'package:reply/ui/core/reply_feedback.dart';
import 'package:reply/ui/core/reply_icon.dart';
import 'package:reply/ui/core/reply_inputs.dart';
import 'package:reply/ui/core/reply_navigation.dart';
import 'package:reply/ui/core/reply_rows.dart';
import 'package:reply/ui/core/reply_theme.dart';
import 'package:reply/ui/core/reply_tokens.dart';

void main() {
  if (!kDebugMode) {
    app.main();
    return;
  }
  runApp(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildReplyTheme(),
      home: const DesignSystemScreen(),
    ),
  );
}

const _palette = {
  'Main/500': ReplyColors.main500,
  'Main/700': ReplyColors.main700,
  'Main/300': ReplyColors.main300,
  'Main/100': ReplyColors.main100,
  'Main/50': ReplyColors.main50,
  'Sub/Error': ReplyColors.error,
  'Sub/Error Light': ReplyColors.errorLight,
  'Sub/Warning': ReplyColors.warning,
  'Sub/Warning Light': ReplyColors.warningLight,
  'Sub/Success': ReplyColors.success,
  'GrayScale/black': ReplyColors.black,
  'GrayScale/900': ReplyColors.gray900,
  'GrayScale/800': ReplyColors.gray800,
  'GrayScale/600': ReplyColors.gray600,
  'GrayScale/400': ReplyColors.gray400,
  'GrayScale/200': ReplyColors.gray200,
  'GrayScale/100': ReplyColors.gray100,
  'GrayScale/White': ReplyColors.white,
};
const _styles = {
  'Title/L': ReplyTextStyles.titleL,
  'Title/L-Bold': ReplyTextStyles.titleLBold,
  'Title/M': ReplyTextStyles.titleM,
  'Title/M-Bold': ReplyTextStyles.titleMBold,
  'Title/S': ReplyTextStyles.titleS,
  'Title/S-Bold': ReplyTextStyles.titleSBold,
  'Body/L': ReplyTextStyles.bodyL,
  'Body/L-Bold': ReplyTextStyles.bodyLBold,
  'Body/ML-Bold': ReplyTextStyles.bodyMLBold,
  'Body/ML': ReplyTextStyles.bodyML,
  'Body/M': ReplyTextStyles.bodyM,
  'Body/M-Bold': ReplyTextStyles.bodyMBold,
  'Body/M-Medium': ReplyTextStyles.bodyMMedium,
  'Body/MS': ReplyTextStyles.bodyMS,
  'Body/MS-Bold': ReplyTextStyles.bodyMSBold,
  'Body/S': ReplyTextStyles.bodyS,
  'Body/S-Medium': ReplyTextStyles.bodySMedium,
  'Body/S-Bold': ReplyTextStyles.bodySBold,
  'Others/Caption': ReplyTextStyles.caption,
  'Others/Caption-Bold': ReplyTextStyles.captionBold,
  'Others/Caption-Small': ReplyTextStyles.captionSmall,
  'Others/Caption-Small-Bold': ReplyTextStyles.captionSmallBold,
};
const _brand = ReplyColors.main500;
const _groups = ['컬러', '타이포', '아이콘', '버튼', '입력', '내비게이션', '알림', '데이터'];

class DesignSystemScreen extends StatefulWidget {
  const DesignSystemScreen({super.key});
  @override
  State<DesignSystemScreen> createState() => _DesignSystemScreenState();
}

class _DesignSystemScreenState extends State<DesignSystemScreen> {
  final anchors = List.generate(_groups.length, (_) => GlobalKey());
  final notice = TextEditingController();
  final menu = TextEditingController();
  final search = TextEditingController();
  final storeName = TextEditingController();
  final newPhrase = TextEditingController();
  final editPhrase = TextEditingController();
  final noticeFocus = FocusNode();
  final menuFocus = FocusNode();
  final searchFocus = FocusNode();
  final pressed = WidgetStatesController({WidgetState.pressed});
  final scroll = ScrollController();
  String? message;
  Timer? timer;
  bool longValues = false;
  bool selected = false;
  bool urgent = true;
  bool dot = true;
  bool divider = true;
  bool more = true;
  bool editing = false;
  ReplyTab tab = ReplyTab.home;
  String phrase = '오늘도 좋은 하루 보내세요.';

  @override
  void dispose() {
    timer?.cancel();
    notice.dispose();
    menu.dispose();
    search.dispose();
    storeName.dispose();
    newPhrase.dispose();
    editPhrase.dispose();
    noticeFocus.dispose();
    menuFocus.dispose();
    searchFocus.dispose();
    pressed.dispose();
    scroll.dispose();
    super.dispose();
  }

  void toast(String text) {
    timer?.cancel();
    setState(() => message = text);
    timer = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => message = null);
    });
  }

  void tap() => toast('버튼을 눌렀어요');
  void blur() => FocusManager.instance.primaryFocus?.unfocus();
  Future<void> dialog() async {
    blur();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => ReplyDialog(
        title: '변경할까요?',
        description: '미리보기에서만 적용됩니다.\n실제 데이터는 변경되지 않아요.',
        confirmLabel: '확인',
        cancelLabel: '취소',
        onConfirm: () => Navigator.pop(ctx, true),
        onCancel: () => Navigator.pop(ctx, false),
      ),
    );
    if (mounted) toast(ok == true ? '확인했어요' : '취소했어요');
  }

  Widget section(int i, String title) => Padding(
    key: anchors[i],
    padding: const EdgeInsets.only(top: 26, bottom: 6),
    child: Text(
      title,
      style: ReplyTextStyles.titleSBold.copyWith(color: ReplyColors.black),
    ),
  );

  Widget caption(String label) => Padding(
    padding: const EdgeInsets.only(top: 16, bottom: 8),
    child: Text(
      label,
      style: ReplyTextStyles.bodySBold.copyWith(color: ReplyColors.gray600),
    ),
  );

  Widget panel(Widget child) => Padding(
    padding: const EdgeInsets.only(top: ReplySpacing.s6),
    child: ReplyCard(child: child),
  );

  Widget swatch(String key, Color color) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      spacing: 12,
      children: [
        Container(
          width: 52,
          height: 40,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            color: color,
            border: Border.all(color: Colors.black12, width: .5),
          ),
        ),
        Expanded(
          child: Text(key.split('/').last, style: ReplyTextStyles.bodyMMedium),
        ),
        Text(
          '#${color.toARGB32().toRadixString(16).substring(2).toUpperCase()}',
          style: ReplyTextStyles.bodyS.copyWith(color: ReplyColors.gray600),
        ),
      ],
    ),
  );

  Widget toggle(String label, bool value, ValueChanged<bool> onChanged) => Row(
    children: [
      Expanded(child: Text(label)),
      Switch.adaptive(
        value: value,
        onChanged: onChanged,
        activeTrackColor: _brand,
      ),
    ],
  );

  Widget field(ReplyInputField child, {bool showFilled = true}) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Wrap(
        spacing: 8,
        children: [
          for (final state in [
            'Default',
            'Focus',
            'Typing',
            if (showFilled) 'Filled',
          ])
            TextButton(
              onPressed: () {
                child.controller.text = ['Typing', 'Filled'].contains(state)
                    ? '테스트 문구'
                    : '';
                if (['Focus', 'Typing'].contains(state)) {
                  child.focusNode!.requestFocus();
                } else {
                  blur();
                }
              },
              style: TextButton.styleFrom(
                padding: const EdgeInsets.all(4),
                minimumSize: const Size(0, 40),
              ),
              child: Text(state),
            ),
        ],
      ),
      child,
    ],
  );

  List<Widget> _colors() => [
    section(0, 'Color  ·  ${_palette.length}'),
    for (final group in ['Main', 'Sub', 'GrayScale']) ...[
      caption(group),
      panel(
        Column(
          children: [
            for (final e in _palette.entries)
              if (e.key.startsWith(group)) swatch(e.key, e.value),
          ],
        ),
      ),
    ],
  ];

  List<Widget> _typography() => [
    section(1, 'Typography  ·  ${_styles.length}'),
    panel(
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final e in _styles.entries) ...[
            caption(
              '${e.key}   ·   ${e.value.fontSize!.toInt()} / ${e.value.fontWeight!.value}',
            ),
            Text('반가워요, 사장님!', style: e.value),
            const Divider(height: 24, color: ReplyColors.gray100),
          ],
        ],
      ),
    ),
  ];

  List<Widget> _icons() => [
    section(2, 'Icons'),
    for (final glyph in ReplyGlyph.values) ...[
      caption('Icon / ${glyph.name}'),
      Align(
        alignment: Alignment.centerLeft,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: glyph == ReplyGlyph.close ? ReplyColors.black : Colors.white,
            borderRadius: ReplyRadius.r12,
          ),
          child: ReplyIcon(glyph),
        ),
      ),
    ],
  ];

  List<Widget> _buttons() => [
    section(3, 'Buttons & Chip'),
    const Text(
      'Default를 길게 눌러 Pressed 예시와 비교해 보세요.',
      style: ReplyTextStyles.bodyS,
    ),
    caption('Button / Primary'),
    ReplyButton.primary(label: 'Default', onPressed: tap),
    const SizedBox(height: 10),
    ReplyButton.primary(label: 'Show Arrow', showArrow: true, onPressed: tap),
    const SizedBox(height: 10),
    _PressedButton.primary(pressed),
    const SizedBox(height: 10),
    const ReplyButton.primary(label: 'Disabled', onPressed: null),
    caption('Button / Primary-Purple'),
    ReplyButton.purple(label: 'Default', onPressed: tap),
    const SizedBox(height: 14),
    _PressedButton.purple(pressed),
    const SizedBox(height: 14),
    const ReplyButton.purple(label: 'Disabled', onPressed: null),
    caption('Button / Text'),
    ReplyButton.text(label: 'Default', onPressed: tap),
    _PressedButton.text(pressed),
    const ReplyButton.text(label: 'Disabled', onPressed: null),
    caption('Button / Text-Simple'),
    ReplyButton.simple(label: '건너뛰기', onPressed: tap),
    caption('Pill Button'),
    for (final type in ReplyPillType.values)
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Wrap(
          spacing: 10,
          runSpacing: 6,
          children: [
            ReplyButton.pill(
              label: '${type.name} · Default',
              type: type,
              onPressed: tap,
            ),
            _PressedButton.pill(pressed, type),
            ReplyButton.pill(label: 'Disabled', type: type, onPressed: null),
          ],
        ),
      ),
    caption('Text Link'),
    Wrap(
      spacing: 16,
      children: [
        ReplyButton.link(label: 'Default', onPressed: tap),
        _PressedButton.link(pressed),
        const ReplyButton.link(label: 'Disabled', onPressed: null),
      ],
    ),
    caption('Select Chip'),
    Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        ReplySelectChip(
          label: '기본',
          selected: selected,
          onSelected: (v) => setState(() => selected = v),
        ),
        ReplySelectChip(
          label: '선택',
          selected: !selected,
          onSelected: (v) => setState(() => selected = !v),
        ),
        const ReplySelectChip(label: '비활성', selected: false, onSelected: null),
      ],
    ),
  ];

  List<Widget> _inputFields() => [
    section(4, 'Inputs'),
    caption('Input Field'),
    field(
      ReplyInputField(
        controller: notice,
        focusNode: noticeFocus,
        placeholder: '공지 내용을 입력하세요',
        maxLength: 40,
      ),
    ),
    caption('Input Field · Show Counter off'),
    ReplyInputField(
      controller: storeName,
      placeholder: '가게 이름',
      showCounter: false,
    ),
    caption('Add Input'),
    field(
      ReplyInputField.add(
        controller: menu,
        focusNode: menuFocus,
        placeholder: '메뉴 이름',
        maxLength: 20,
        onConfirm: (_) {
          blur();
          toast('확인했어요');
        },
      ),
      showFilled: false,
    ),
    caption('Search Bar'),
    field(
      ReplyInputField.search(
        controller: search,
        focusNode: searchFocus,
        placeholder: '키워드 검색',
        onSearch: (_) {
          blur();
          toast('검색했어요');
        },
      ),
    ),
    caption('Phrase Row · Default / Editing'),
    if (!editing)
      ReplyPhraseRow.display(
        text: phrase,
        onEdit: () {
          editPhrase.text = phrase;
          setState(() => editing = true);
        },
      )
    else
      ReplyPhraseRow.edit(
        controller: editPhrase,
        placeholder: '기본 문구',
        maxLength: 100,
        onDelete: () {
          setState(() {
            phrase = '새 문구를 입력하세요';
            editing = false;
          });
          toast('미리보기에서 삭제했어요');
        },
        onSave: (v) {
          setState(() {
            phrase = v;
            editing = false;
          });
          toast('저장했어요');
        },
      ),
    caption('Phrase Row · Empty / Focus / Typing / Filled'),
    ReplyPhraseRow.create(
      controller: newPhrase,
      placeholder: '문구를 입력하세요',
      maxLength: 100,
      onCancel: () {
        blur();
        newPhrase.clear();
      },
      onAdd: (v) {
        blur();
        setState(() {
          phrase = v;
          editing = false;
        });
        newPhrase.clear();
        toast('문구를 추가했어요');
      },
    ),
  ];

  List<Widget> _navigation() => [
    section(5, 'Navigation'),
    caption('Top Bar'),
    ReplyTopBar(title: '상세 화면', onBack: tap),
    caption('App Bar · Home'),
    ReplyAppBar.home(
      onTicket: () => toast('크레딧'),
      onNotification: () => toast('알림'),
    ),
    caption('App Bar · Title'),
    ReplyAppBar.title(title: '마이', onSettings: () => toast('설정')),
    caption('Section Title'),
    toggle('Show Action', more, (v) => setState(() => more = v)),
    ReplySectionTitle(
      title: '최근 만든 답글',
      action: more ? ReplyButton.link(label: '전체보기', onPressed: tap) : null,
    ),
    caption('Bottom Navigation · 홈 / 마이'),
    ReplyBottomNavigation(
      selectedTab: tab,
      onTabSelected: (v) => setState(() => tab = v),
    ),
  ];

  List<Widget> _feedback() => [
    section(6, 'Feedback'),
    caption('Dialog'),
    ReplyButton.primary(label: '다이얼로그 열기', onPressed: dialog),
    caption('Toast'),
    ReplyButton.purple(label: '토스트 표시', onPressed: () => toast('변경사항을 저장했어요')),
  ];

  List<Widget> _rows() => [
    section(7, 'Rows'),
    caption('Reply Row · ReplyCard'),
    toggle('긴 태그·시각·반응 수', longValues, (v) => setState(() => longValues = v)),
    toggle('Urgent', urgent, (v) => setState(() => urgent = v)),
    toggle('Divider', divider, (v) => setState(() => divider = v)),
    panel(
      ReplyHistoryRow(
        review: '미리보기용 예시 리뷰입니다.',
        reply: '방문해 주셔서 감사합니다. 다음에도 정성껏 준비하겠습니다.',
        time: longValues ? '2026년 12월 24일 오후 10시 23분' : '방금',
        urgent: urgent,
        showDivider: divider,
        onTap: tap,
        situationTag: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: const BoxDecoration(
            color: ReplyColors.main50,
            borderRadius: ReplyRadius.r4,
          ),
          child: Text(
            longValues ? '포장과 배달에 대한 칭찬' : '칭찬',
            style: ReplyTextStyles.captionBold.copyWith(color: _brand),
          ),
        ),
      ),
    ),
    caption('Count Row'),
    toggle('Show Dot', dot, (v) => setState(() => dot = v)),
    panel(ReplyCountRow(label: '이번 달 답글', count: '24건', showDot: dot)),
    caption('Rank Row · 늘었어요 / 줄었어요 / 같아요'),
    panel(
      Column(
        children: [
          for (final change in ReplyRankChange.values)
            ReplyRankRow(
              rank: change.index + 1,
              title: ['맛', '포장', '배달'][change.index],
              count: ['12건', '8건', '5건'][change.index],
              change: change,
              changeText: ['2건 늘었어요', '1건 줄었어요', '지난달과 같아요'][change.index],
              action: ReplyButton.link(label: '더보기', onPressed: tap),
            ),
        ],
      ),
    ),
    caption('Menu Reaction Row'),
    panel(
      ReplyMenuReactionRow(
        menu: '카페라떼',
        good: longValues ? '123,456,789,012,345' : '12',
        bad: longValues ? '234,567,890,123,456' : '3',
      ),
    ),
    caption('Review Quote'),
    const ReplyReviewQuote(
      review: '테스트용 문구입니다. 다음에 또 방문할게요.',
      meta: '예시 고객 · 오늘',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    if (!kDebugMode) return const SizedBox.shrink();
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        centerTitle: false,
        title: Row(
          spacing: 10,
          children: [
            Image.asset('assets/ui/logo.png', height: 30),
            const Flexible(
              child: Text(
                'Reply UI',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: ReplyTextStyles.bodyLBold,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: '키보드 닫기',
            onPressed: blur,
            icon: const Icon(Icons.keyboard_hide_outlined),
          ),
          IconButton(
            tooltip: '맨 위로',
            onPressed: () {
              blur();
              scroll.animateTo(
                0,
                duration: const Duration(milliseconds: 350),
                curve: Curves.easeOut,
              );
            },
            icon: const Icon(Icons.vertical_align_top),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(44),
          child: SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              children: [
                for (int i = 0; i < _groups.length; i++)
                  TextButton(
                    onPressed: () {
                      blur();
                      Scrollable.ensureVisible(
                        anchors[i].currentContext!,
                        duration: const Duration(milliseconds: 320),
                        curve: Curves.easeOut,
                      );
                    },
                    child: Text(_groups[i], style: ReplyTextStyles.bodySBold),
                  ),
              ],
            ),
          ),
        ),
      ),
      body: SafeArea(
        child: Stack(
          children: [
            GestureDetector(
              onTap: blur,
              child: Scrollbar(
                controller: scroll,
                child: SingleChildScrollView(
                  controller: scroll,
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 60),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ..._colors(),
                      ..._typography(),
                      ..._icons(),
                      ..._buttons(),
                      ..._inputFields(),
                      ..._navigation(),
                      ..._feedback(),
                      ..._rows(),
                    ],
                  ),
                ),
              ),
            ),
            if (message != null)
              Positioned(
                bottom: 20,
                left: 12,
                right: 12,
                child: IgnorePointer(
                  child: Center(child: ReplyToast(message: message!)),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

void _noop() {}

// 공통 버튼의 실제 스타일을 사용해 터치 없이도 눌림 상태를 비교한다.
class _PressedButton extends ReplyButton {
  final WidgetStatesController states;
  const _PressedButton.primary(this.states)
    : super.primary(label: 'Pressed', onPressed: _noop);
  const _PressedButton.purple(this.states)
    : super.purple(label: 'Pressed', onPressed: _noop);
  const _PressedButton.text(this.states)
    : super.text(label: 'Pressed', onPressed: _noop);
  const _PressedButton.link(this.states)
    : super.link(label: 'Pressed', onPressed: _noop);
  const _PressedButton.pill(this.states, ReplyPillType variant)
    : super.pill(label: 'Pressed', type: variant, onPressed: _noop);
  @override
  Widget build(BuildContext context) {
    final button = super.build(context);
    if (button is! TextButton) return IgnorePointer(child: button);
    return IgnorePointer(
      child: TextButton(
        onPressed: _noop,
        statesController: states,
        style: button.style,
        clipBehavior: Clip.none,
        child: button.child!,
      ),
    );
  }
}
