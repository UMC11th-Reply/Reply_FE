import 'package:flutter/material.dart';

import '../../data/services/keyboard_service.dart';
import '../core/reply_buttons.dart';
import '../core/reply_feedback.dart';
import '../core/reply_icon.dart';
import '../core/reply_navigation.dart';
import '../core/reply_tokens.dart';
import 'reply_logo_tile.dart';

/// A102 키보드 설정 안내. 온보딩과 설정의 키보드 가이드에서 함께 쓴다.
class KeyboardGuideScreen extends StatefulWidget {
  const KeyboardGuideScreen({
    super.key,
    required this.location,
    this.resumed = false,
    required this.onBack,
    this.onSkip,
    required this.onEnabled,
  });

  /// 이 화면의 경로. 설정에 다녀오는 동안 앱이 종료되면 여기로 돌아온다.
  final String location;

  /// 설정에 다녀오는 동안 앱이 종료돼 다시 열린 경우.
  final bool resumed;

  /// 첫 장에서 뒤로 갈 때 부른다.
  final VoidCallback onBack;

  /// 없으면 건너뛰기를 보여 주지 않는다.
  final VoidCallback? onSkip;
  final VoidCallback onEnabled;

  @override
  State<KeyboardGuideScreen> createState() => _KeyboardGuideScreenState();
}

class _KeyboardGuideScreenState extends State<KeyboardGuideScreen> {
  static const _keyboard = KeyboardService();

  late final AppLifecycleListener _lifecycle;
  late var _page = widget.resumed ? 2 : 0;
  late var _waiting = widget.resumed;
  var _returned = false;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _check);
    if (widget.resumed) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _check());
    }
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _openSettings() async {
    _waiting = true;
    await _keyboard.openSettings(
      resumeLocation: '${widget.location}?resumed=true',
    );
  }

  /// 설정을 연 뒤에는 키보드가 켜질 때까지 앱으로 돌아올 때마다 확인한다.
  Future<void> _check() async {
    // 건너뛰어 다른 화면이 위에 있으면 확인하지 않는다.
    if (!_waiting || ModalRoute.isCurrentOf(context) == false) return;
    _waiting = false;
    // 앱이 종료되지 않고 돌아왔으면 남겨 둔 경로를 지운다.
    await _keyboard.takeResumeLocation();
    final enabled = await _keyboard.isReplyEnabled();
    if (!mounted) return;
    setState(() => _returned = true);
    if (enabled) {
      widget.onEnabled();
    } else {
      _waiting = true;
      showOnboardingToast(context, 'Reply 키보드가 꺼져 있어요');
    }
  }

  @override
  Widget build(BuildContext context) {
    final (title, subtitle) = switch (_page) {
      0 => ("설정에서 '키보드'를\n눌러 주세요", 'Reply 설정 화면에서 아래쪽에 있어요'),
      1 => ('스위치 두 개를\n모두 켜 주세요', "확인 창이 뜨면 '허용'을 눌러 주세요"),
      _ => ('이제 직접 해볼까요?', '[설정 열기]를 누르면 Reply 설정 화면으로\n바로 이동해요'),
    };
    return Scaffold(
      body: SafeArea(
        minimum: const EdgeInsets.only(bottom: 32),
        child: Column(
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.only(left: ReplySpacing.s6),
                child: ReplyBarButton(
                  ReplyGlyph.back,
                  '뒤로가기',
                  _page == 0 ? widget.onBack : () => setState(() => _page--),
                ),
              ),
            ),
            _Progress(step: _page + 1),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) => SingleChildScrollView(
                  key: ValueKey(_page),
                  padding: EdgeInsets.fromLTRB(
                    24,
                    _page == 2 ? 31 : 28,
                    24,
                    24,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        title,
                        style: ReplyTextStyles.titleSBold.copyWith(
                          color: ReplyColors.black,
                        ),
                      ),
                      const SizedBox(height: ReplySpacing.s8),
                      Text(subtitle, style: onboardingSubtitleStyle),
                      SizedBox(height: _page == 2 ? 31 : 28),
                      if (_page == 2)
                        const _Summary()
                      else
                        SizedBox(
                          // 작은 화면에서는 예시를 줄여 버튼과 함께 보이게 한다.
                          height: (constraints.maxHeight - 180).clamp(240, 452),
                          child: FittedBox(
                            child: _page == 0
                                ? const _AppSettingsMock()
                                : const _KeyboardSettingsMock(),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            if (_page == 2)
              ReplyButton.simple(
                label: '다시 보기',
                onPressed: () => setState(() => _page = 0),
              )
            else if (widget.onSkip case final onSkip?)
              ReplyButton.simple(label: '건너뛰기', onPressed: onSkip),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: SizedBox(
                width: double.infinity,
                child: ReplyButton.purple(
                  label: _page < 2
                      ? '다음'
                      : _returned
                      ? '설정 다시 열기'
                      : '설정 열기',
                  onPressed: _page < 2
                      ? () => setState(() => _page++)
                      : _openSettings,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 키보드와 하단 버튼에 가리지 않도록 Scaffold의 SnackBar 위치를 쓴다.
void showOnboardingToast(
  BuildContext context,
  String message, {
  double bottom = 120,
}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        behavior: SnackBarBehavior.floating,
        margin: EdgeInsets.fromLTRB(16, 0, 16, bottom),
        duration: const Duration(seconds: 2),
        content: Center(heightFactor: 1, child: ReplyToast(message: message)),
      ),
    );
}

class _Progress extends StatelessWidget {
  const _Progress({required this.step});

  final int step;

  @override
  Widget build(BuildContext context) => Semantics(
    label: '3단계 중 $step단계',
    child: Padding(
      padding: const EdgeInsets.fromLTRB(24, 6, 24, 0),
      child: Row(
        spacing: ReplySpacing.s6,
        children: [
          for (var i = 0; i < 3; i++)
            Expanded(
              child: Container(
                height: 5,
                decoration: BoxDecoration(
                  color: i < step ? ReplyColors.main500 : ReplyColors.gray200,
                  borderRadius: ReplyRadius.r100,
                ),
              ),
            ),
        ],
      ),
    ),
  );
}

class _Summary extends StatelessWidget {
  const _Summary();

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _step(1, "'Reply'에서 키보드 항목에 들어가주세요", const [
        _SettingRow('키보드', icon: _RowIcon.keyboard, chevron: true, large: true),
      ]),
      const SizedBox(height: 31),
      _step(2, '아래 두가지 접근을 모두 활성화 시켜주세요', const [
        _SettingRow('Reply 키보드', toggle: true, large: true),
        _SettingRow('전체 접근 허용', toggle: true, large: true),
      ]),
    ],
  );

  Widget _step(int number, String title, List<Widget> rows) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: ReplySpacing.s12,
    children: [
      Container(
        width: 26,
        height: 26,
        alignment: Alignment.center,
        decoration: const BoxDecoration(
          color: ReplyColors.main500,
          shape: BoxShape.circle,
        ),
        child: Text(
          '$number',
          textScaler: TextScaler.noScaling,
          style: ReplyTextStyles.bodyMSBold.copyWith(
            color: ReplyColors.white,
            height: 1,
          ),
        ),
      ),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 1),
              child: Text(
                title,
                style: ReplyTextStyles.bodyMBold.copyWith(
                  color: ReplyColors.black,
                ),
              ),
            ),
            const SizedBox(height: ReplySpacing.s8),
            for (final row in rows)
              Container(
                margin: const EdgeInsets.only(top: ReplySpacing.s4),
                padding: const EdgeInsets.symmetric(vertical: 3),
                decoration: BoxDecoration(
                  color: ReplyColors.white,
                  borderRadius: ReplyRadius.r14,
                  border: Border.all(color: ReplyColors.gray100),
                  boxShadow: const [
                    // Figma blur 18과 같은 퍼짐(표준편차 9)이 되는 값.
                    BoxShadow(
                      color: Color(0x122A168F),
                      offset: Offset(0, 6),
                      blurRadius: 14.7,
                    ),
                  ],
                ),
                child: row,
              ),
          ],
        ),
      ),
    ],
  );
}

/// 튜토리얼 1. iPhone 설정의 Reply 화면 예시.
class _AppSettingsMock extends StatelessWidget {
  const _AppSettingsMock();

  @override
  Widget build(BuildContext context) => const _PhoneMock(
    title: 'Reply 키보드',
    semanticLabel: 'iPhone 설정의 Reply 화면 예시. 목록에서 키보드를 누르세요.',
    tip: OnboardingTip(message: '키보드를 클릭해주세요!', arrow: 37),
    tipOffset: Offset(5, 224),
    children: [
      _MockHeading('Reply 키보드 접근 허용'),
      _MockGroup([
        _SettingRow('Siri', icon: _RowIcon.siri, chevron: true),
        _SettingRow('검색', icon: _RowIcon.search, chevron: true),
        _SettingRow('셀룰러 데이터', icon: _RowIcon.cellular, toggle: true),
        _SettingRow('키보드', icon: _RowIcon.keyboard, chevron: true),
      ]),
      SizedBox(height: 22),
      _MockHeading('선호하는 언어'),
      _MockGroup([
        _SettingRow('언어', icon: _RowIcon.language, value: '한국어', chevron: true),
      ]),
    ],
  );
}

/// 튜토리얼 2. 키보드 스위치 두 개가 있는 화면 예시.
class _KeyboardSettingsMock extends StatelessWidget {
  const _KeyboardSettingsMock();

  @override
  Widget build(BuildContext context) => _PhoneMock(
    title: '키보드',
    semanticLabel: 'iPhone 설정의 키보드 화면 예시. Reply 키보드와 전체 접근 허용 스위치를 모두 켜세요.',
    tip: const OnboardingTip(message: '스위치를 모두 켜주세요!', arrow: 116),
    tipOffset: const Offset(180, 61),
    children: [
      const _MockGroup([
        _SettingRow('Reply 키보드', toggle: true),
        _SettingRow('전체 접근 허용', toggle: false),
      ]),
      Padding(
        padding: const EdgeInsets.fromLTRB(28, 8, 28, 0),
        child: Text(
          '전체 접근을 허용하면 키보드가 네트워크를 쓸 수 있어요. 키보드 개발자가 입력 내용에 접근할 수 있으니 믿을 수 있는 키보드만 허용하세요.',
          style: ReplyTextStyles.caption.copyWith(
            color: ReplyColors.gray600,
            fontSize: 11.5,
            fontWeight: FontWeight.w400,
          ),
        ),
      ),
    ],
  );
}

class _PhoneMock extends StatelessWidget {
  const _PhoneMock({
    required this.title,
    required this.semanticLabel,
    required this.tip,
    required this.tipOffset,
    required this.children,
  });

  final String title;
  final String semanticLabel;
  final Widget tip;
  final Offset tipOffset;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Semantics(
    label: semanticLabel,
    excludeSemantics: true,
    child: MediaQuery.withNoTextScaling(
      child: Container(
        width: 342,
        height: 452,
        decoration: BoxDecoration(
          color: const Color(0xFFF2F2F7),
          borderRadius: BorderRadius.circular(31),
          boxShadow: const [
            // Figma blur 31과 같은 퍼짐(표준편차 15.5)이 되는 값.
            BoxShadow(
              color: Color(0x1F261A66),
              offset: Offset(0, 10.3),
              blurRadius: 26,
            ),
          ],
        ),
        // 테두리가 안쪽 배치를 밀지 않도록 위에 그린다.
        foregroundDecoration: BoxDecoration(
          borderRadius: BorderRadius.circular(31),
          border: Border.all(color: ReplyColors.gray200, width: 1.3),
        ),
        child: Stack(
          children: [
            Align(
              alignment: Alignment.topCenter,
              child: Container(
                width: 140,
                height: 28,
                decoration: const BoxDecoration(
                  color: Colors.black,
                  borderRadius: BorderRadius.vertical(
                    bottom: Radius.circular(20),
                  ),
                ),
              ),
            ),
            Positioned(
              left: 33,
              top: 12,
              child: Text(
                '9:41',
                style: ReplyTextStyles.bodySBold.copyWith(
                  color: ReplyColors.black,
                  height: 1.4,
                ),
              ),
            ),
            Positioned(
              left: 249,
              top: 16,
              child: Image.asset(
                'assets/ui/setting_status.png',
                width: 71,
                height: 13,
              ),
            ),
            Positioned(
              left: 14,
              top: 51,
              child: Container(
                width: 38.6,
                height: 38.6,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  color: ReplyColors.white,
                  shape: BoxShape.circle,
                  boxShadow: ReplyShadows.bottomNavigation,
                ),
                child: const ReplyIcon(ReplyGlyph.back, size: 22),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              top: 58,
              child: Text(
                title,
                textAlign: TextAlign.center,
                style: ReplyTextStyles.bodyMBold.copyWith(
                  color: ReplyColors.black,
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              top: 105.3,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: children,
              ),
            ),
            Positioned(left: tipOffset.dx, top: tipOffset.dy, child: tip),
          ],
        ),
      ),
    ),
  );
}

/// 누를 곳을 가리키는 검은 말풍선. [arrow]는 왼쪽에서 화살표까지의 거리다.
class OnboardingTip extends StatelessWidget {
  const OnboardingTip({super.key, required this.message, required this.arrow});

  final String message;
  final double arrow;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: ReplyColors.black,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          message,
          style: ReplyTextStyles.bodySMedium.copyWith(color: ReplyColors.white),
        ),
      ),
      Padding(
        padding: EdgeInsets.only(left: arrow - 7),
        child: const CustomPaint(size: Size(14, 7), painter: _ArrowPainter()),
      ),
    ],
  );
}

class _ArrowPainter extends CustomPainter {
  const _ArrowPainter();

  @override
  void paint(Canvas canvas, Size size) => canvas.drawPath(
    Path()
      ..lineTo(size.width, 0)
      ..lineTo(size.width / 2, size.height)
      ..close(),
    Paint()..color = ReplyColors.black,
  );

  @override
  bool shouldRepaint(_ArrowPainter oldDelegate) => false;
}

class _MockHeading extends StatelessWidget {
  const _MockHeading(this.label);

  final String label;

  @override
  Widget build(BuildContext context) => Container(
    height: 27,
    padding: const EdgeInsets.symmetric(horizontal: 28),
    child: Text(
      label,
      style: ReplyTextStyles.captionBold.copyWith(
        color: ReplyColors.gray800,
        fontSize: 13,
      ),
    ),
  );
}

class _MockGroup extends StatelessWidget {
  const _MockGroup(this.rows);

  final List<_SettingRow> rows;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.symmetric(horizontal: 14),
    decoration: BoxDecoration(
      color: ReplyColors.white,
      borderRadius: BorderRadius.circular(21),
    ),
    child: Column(
      children: [
        for (final (index, row) in rows.indexed)
          Stack(
            children: [
              row,
              if (index < rows.length - 1)
                Positioned(
                  left: row.icon == null ? 14 : 48,
                  right: 13,
                  bottom: 0,
                  height: .5,
                  child: const ColoredBox(color: Color(0xFFDCDCE0)),
                ),
            ],
          ),
      ],
    ),
  );
}

enum _RowIcon { siri, search, cellular, keyboard, language }

class _SettingRow extends StatelessWidget {
  const _SettingRow(
    this.label, {
    this.icon,
    this.value,
    this.toggle,
    this.chevron = false,
    this.large = false,
  });

  final String label;
  final _RowIcon? icon;
  final String? value;
  final bool? toggle;
  final bool chevron;

  /// 폰 예시 안에서는 줄인 크기, 튜토리얼 3에서는 원래 크기로 쓴다.
  final bool large;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: 44.75),
    padding: large
        ? EdgeInsets.only(left: icon == null ? 16 : 13, right: 17)
        : EdgeInsets.only(left: icon == null ? 14 : 11.5, right: 15),
    child: Row(
      spacing: large ? 13 : 11.5,
      children: [
        if (icon case final icon?)
          Image.asset(
            'assets/ui/setting_${icon.name}.png',
            width: large ? 29 : 25.5,
            height: large ? 29 : 25.5,
            excludeFromSemantics: true,
          ),
        Expanded(
          child: Text(
            label,
            style:
                (large
                        ? ReplyTextStyles.bodyMMedium
                        : ReplyTextStyles.bodySMedium)
                    .copyWith(color: ReplyColors.black),
          ),
        ),
        if (value case final value?)
          Text(
            value,
            style: ReplyTextStyles.bodyS.copyWith(color: ReplyColors.gray600),
          ),
        if (chevron)
          ReplyIcon(
            ReplyGlyph.chevron,
            size: large ? 24 : 21,
            color: const Color(0xFFC4C4C7),
          ),
        if (toggle case final on?)
          Container(
            width: large ? 48 : 42,
            height: large ? 28 : 25,
            padding: const EdgeInsets.all(2),
            alignment: on ? Alignment.centerRight : Alignment.centerLeft,
            decoration: BoxDecoration(
              color: on ? const Color(0xFF34C759) : ReplyColors.gray200,
              borderRadius: ReplyRadius.r100,
            ),
            child: DecoratedBox(
              decoration: const BoxDecoration(
                color: ReplyColors.white,
                shape: BoxShape.circle,
              ),
              child: SizedBox.square(dimension: large ? 24 : 21),
            ),
          ),
      ],
    ),
  );
}
