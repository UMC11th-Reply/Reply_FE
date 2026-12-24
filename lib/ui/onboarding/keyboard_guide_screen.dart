import 'package:flutter/material.dart';

import '../../data/services/keyboard_service.dart';
import '../core/reply_buttons.dart';
import '../core/reply_feedback.dart';
import '../core/reply_icon.dart';
import '../core/reply_tokens.dart';
import 'reply_logo_tile.dart';

/// A102 키보드 설정 안내. 온보딩과 설정의 키보드 가이드에서 함께 쓴다.
class KeyboardGuideScreen extends StatefulWidget {
  const KeyboardGuideScreen({
    super.key,
    required this.onSkip,
    required this.onEnabled,
  });

  final VoidCallback onSkip;
  final VoidCallback onEnabled;

  @override
  State<KeyboardGuideScreen> createState() => _KeyboardGuideScreenState();
}

class _KeyboardGuideScreenState extends State<KeyboardGuideScreen> {
  static const _keyboard = KeyboardService();

  late final AppLifecycleListener _lifecycle;
  var _page = 0;
  var _waiting = false;
  var _returned = false;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _check);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  Future<void> _openSettings() async {
    _waiting = true;
    await _keyboard.openSettings();
  }

  /// 설정에서 돌아왔을 때만 확인한다.
  Future<void> _check() async {
    if (!_waiting) return;
    _waiting = false;
    final enabled = await _keyboard.isReplyEnabled();
    if (!mounted) return;
    setState(() => _returned = true);
    if (enabled) {
      widget.onEnabled();
    } else {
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
            _Progress(step: _page + 1),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) => SingleChildScrollView(
                  key: ValueKey(_page),
                  padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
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
                      const SizedBox(height: 28),
                      if (_page == 2)
                        const _Summary()
                      else
                        SizedBox(
                          // 작은 화면에서는 예시를 줄여 버튼과 함께 보이게 한다.
                          height: (constraints.maxHeight - 180).clamp(240, 450),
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
            if (_page != 1)
              ReplyButton.simple(
                label: _page == 0 ? '건너뛰기' : '다시 보기',
                onPressed: _page == 0
                    ? widget.onSkip
                    : () => setState(() => _page = 0),
              ),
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
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
      child: Row(
        spacing: ReplySpacing.s6,
        children: [
          for (var i = 0; i < 3; i++)
            Expanded(
              child: Container(
                height: 4,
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
        _SettingRow('키보드', icon: _RowIcon.keyboard, chevron: true),
      ]),
      const SizedBox(height: ReplySpacing.s28),
      _step(2, '아래 두가지 접근을 모두 활성화 시켜주세요', const [
        _SettingRow('Reply 키보드', toggle: true),
        _SettingRow('전체 접근 허용', toggle: true),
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
          style: ReplyTextStyles.captionBold.copyWith(color: ReplyColors.white),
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
            const SizedBox(height: ReplySpacing.s4),
            for (final row in rows)
              Container(
                margin: const EdgeInsets.only(top: ReplySpacing.s6),
                padding: const EdgeInsets.symmetric(vertical: 3),
                decoration: const BoxDecoration(
                  color: ReplyColors.white,
                  borderRadius: ReplyRadius.r14,
                  boxShadow: [
                    BoxShadow(
                      color: Color(0x0F000000),
                      offset: Offset(0, 4),
                      blurRadius: 12,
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
    tip: OnboardingTip(message: '키보드를 클릭해주세요!', arrow: 38),
    tipOffset: Offset(4, 222),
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
    tipOffset: const Offset(180, 60),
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
        height: 450,
        decoration: BoxDecoration(
          color: const Color(0xFFF2F1F7),
          borderRadius: BorderRadius.circular(28),
          border: Border.all(color: ReplyColors.gray200),
          boxShadow: const [
            BoxShadow(
              color: Color(0x14000000),
              offset: Offset(0, 8),
              blurRadius: 20,
            ),
          ],
        ),
        child: Stack(
          children: [
            Align(
              alignment: Alignment.topCenter,
              child: Container(
                width: 142,
                height: 27,
                decoration: const BoxDecoration(
                  color: Colors.black,
                  borderRadius: BorderRadius.vertical(
                    bottom: Radius.circular(16),
                  ),
                ),
              ),
            ),
            Positioned(
              left: 32,
              top: 11,
              child: Text(
                '9:41',
                style: ReplyTextStyles.bodySBold.copyWith(
                  color: ReplyColors.black,
                  height: 1.4,
                ),
              ),
            ),
            const Positioned(
              right: 14,
              top: 13,
              child: Row(
                spacing: 3,
                children: [
                  Icon(Icons.signal_cellular_alt_rounded, size: 16),
                  Icon(Icons.wifi_rounded, size: 16),
                  RotatedBox(
                    quarterTurns: 1,
                    child: Icon(Icons.battery_full_rounded, size: 16),
                  ),
                ],
              ),
            ),
            Positioned(
              left: 14,
              top: 50,
              child: Container(
                width: 38,
                height: 38,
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
                style: ReplyTextStyles.bodyMSBold.copyWith(
                  color: ReplyColors.black,
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              top: 104,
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
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(28, 2, 28, 8),
    child: Text(
      label,
      style: ReplyTextStyles.captionBold.copyWith(color: ReplyColors.gray800),
    ),
  );
}

class _MockGroup extends StatelessWidget {
  const _MockGroup(this.rows);

  final List<Widget> rows;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.symmetric(horizontal: 14),
    decoration: const BoxDecoration(
      color: ReplyColors.white,
      borderRadius: ReplyRadius.r20,
    ),
    child: Column(children: rows),
  );
}

enum _RowIcon {
  siri(Icons.blur_on_rounded, Color(0xFF1B1B3A)),
  search(Icons.search_rounded, Color(0xFF8E8E93)),
  cellular(Icons.cell_tower_rounded, Color(0xFF34C759)),
  keyboard(Icons.keyboard_alt_outlined, Color(0xFF8E8E93)),
  language(Icons.language_rounded, Color(0xFF2F7CF6));

  const _RowIcon(this.glyph, this.color);
  final IconData glyph;
  final Color color;
}

class _SettingRow extends StatelessWidget {
  const _SettingRow(
    this.label, {
    this.icon,
    this.value,
    this.toggle,
    this.chevron = false,
  });

  final String label;
  final _RowIcon? icon;
  final String? value;
  final bool? toggle;
  final bool chevron;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: 45),
    padding: const EdgeInsets.symmetric(horizontal: 14),
    child: Row(
      spacing: ReplySpacing.s10,
      children: [
        if (icon case final icon?)
          Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              color: icon.color,
              borderRadius: ReplyRadius.r6,
            ),
            child: Icon(icon.glyph, size: 17, color: ReplyColors.white),
          ),
        Expanded(
          child: Text(
            label,
            style: ReplyTextStyles.bodySMedium.copyWith(
              color: ReplyColors.black,
            ),
          ),
        ),
        if (value case final value?)
          Text(
            value,
            style: ReplyTextStyles.bodyS.copyWith(color: ReplyColors.gray600),
          ),
        if (chevron)
          const ReplyIcon(
            ReplyGlyph.chevron,
            size: 18,
            color: ReplyColors.gray400,
          ),
        if (toggle case final on?)
          Container(
            width: 44,
            height: 25,
            padding: const EdgeInsets.all(2),
            alignment: on ? Alignment.centerRight : Alignment.centerLeft,
            decoration: BoxDecoration(
              color: on ? const Color(0xFF65C466) : ReplyColors.gray200,
              borderRadius: ReplyRadius.r100,
            ),
            child: const DecoratedBox(
              decoration: BoxDecoration(
                color: ReplyColors.white,
                shape: BoxShape.circle,
              ),
              child: SizedBox.square(dimension: 21),
            ),
          ),
      ],
    ),
  );
}
