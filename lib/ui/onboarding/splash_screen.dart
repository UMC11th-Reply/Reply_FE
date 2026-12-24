import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/reply_buttons.dart';
import '../core/reply_tokens.dart';
import 'reply_logo_tile.dart';

/// A101 스플래시. 모션은 팀 프로토타입, 마지막 정지 화면은 Figma 15:24645를 따른다.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key, required this.onStart, required this.onLogin});

  final VoidCallback onStart;
  final VoidCallback onLogin;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

/// 선언 순서가 재생 순서다.
enum _Phase { typing, key, press, reply, store, hearts, logo, cta }

const _curve = Cubic(.2, .8, .2, 1);
const _stageSize = Size(390, 844);
const _bubbleGray = Color(0xFFF1F2F4);
const _storeLine = Color(0xFFE6E1FA);
const _storeWindow = Color(0xFFEEEBFD);
const _storeDoor = Color(0xFFDDD8FB);
const _heartRed = Color(0xFFEF4444);
const _heartCoral = Color(0xFFF87171);
const _heartPink = Color(0xFFFCA5A5);
const _heartsDuration = Duration(milliseconds: 1400);

class _SplashScreenState extends State<SplashScreen> {
  final _timers = <Timer>[];
  var _started = false;
  var _reduceMotion = false;
  var _phase = _Phase.typing;
  var _typed = '';
  var _questions = 0;

  Duration get _duration =>
      _reduceMotion ? Duration.zero : const Duration(milliseconds: 500);

  bool _between(_Phase from, _Phase until) =>
      _phase.index >= from.index && _phase.index < until.index;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (_reduceMotion) {
      _phase = _Phase.cta;
    } else {
      _play();
    }
  }

  @override
  void dispose() {
    for (final timer in _timers) {
      timer.cancel();
    }
    super.dispose();
  }

  void _play() {
    void at(int ms, VoidCallback change) =>
        _timers.add(Timer(Duration(milliseconds: ms), () => setState(change)));

    at(300, () => _typed = '맛있게');
    at(650, () => _typed = '맛있게 드셔서 감사합니다ㅎ');
    at(1050, () {
      _typed = '';
      _questions = 1;
    });
    at(1350, () => _typed = '또 오세요ㅎㅎ');
    at(1750, () {
      _typed = '';
      _questions = 2;
    });
    at(2050, () => _phase = _Phase.key);
    at(2500, () => _phase = _Phase.press);
    at(2950, () => _phase = _Phase.reply);
    at(3750, () => _phase = _Phase.store);
    at(4250, () => _phase = _Phase.hearts);
    at(5650, () => _phase = _Phase.logo);
    at(6150, () => _phase = _Phase.cta);
  }

  Widget _reveal({
    required bool visible,
    required Widget child,
    double scale = 1,
  }) => AnimatedOpacity(
    opacity: visible ? 1 : 0,
    duration: _duration,
    curve: _curve,
    child: AnimatedScale(
      scale: scale,
      duration: _duration,
      curve: _curve,
      child: child,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final showCta = _phase == _Phase.cta;
    return Scaffold(
      body: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.3,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // 모션의 회색 말풍선이 보이도록 로고가 나올 때까지 흰 배경을 쓴다.
            AnimatedContainer(
              duration: _duration,
              color: _phase.index >= _Phase.logo.index
                  ? ReplyColors.background
                  : ReplyColors.white,
            ),
            Align(
              alignment: Alignment.topCenter,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: SizedBox.fromSize(size: _stageSize, child: _stage()),
              ),
            ),
            Align(
              alignment: Alignment.bottomCenter,
              child: SafeArea(
                top: false,
                minimum: const EdgeInsets.fromLTRB(16, 0, 16, 36),
                child: IgnorePointer(
                  ignoring: !showCta,
                  child: _rise(visible: showCta, offset: 20, child: _cta()),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _rise({
    required bool visible,
    required double offset,
    required Widget child,
  }) => AnimatedOpacity(
    opacity: visible ? 1 : 0,
    duration: _duration,
    curve: _curve,
    child: AnimatedContainer(
      duration: _duration,
      curve: _curve,
      transform: Matrix4.translationValues(0, visible ? 0 : offset, 0),
      child: child,
    ),
  );

  Widget _cta() => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            '이미 계정이 있나요?',
            style: ReplyTextStyles.bodyM.copyWith(color: ReplyColors.gray600),
          ),
          TextButton(
            onPressed: widget.onLogin,
            style: TextButton.styleFrom(
              minimumSize: const Size(0, 44),
              padding: const EdgeInsets.symmetric(horizontal: ReplySpacing.s8),
              foregroundColor: ReplyColors.main500,
              textStyle: ReplyTextStyles.bodyMMedium.copyWith(
                decoration: TextDecoration.underline,
                decorationColor: ReplyColors.main500,
              ),
            ),
            child: const Text('로그인'),
          ),
        ],
      ),
      SizedBox(
        width: double.infinity,
        child: ReplyButton.purple(label: '시작하기', onPressed: widget.onStart),
      ),
    ],
  );

  Widget _stage() {
    final showLogo = _phase.index >= _Phase.logo.index;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        ExcludeSemantics(
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              const SizedBox.expand(),
              Positioned(left: -255, top: 190, child: _ripple()),
              _bubble(),
              Positioned(
                left: 288,
                top: 262,
                child: _question(1, 30, ReplyColors.gray400),
              ),
              Positioned(
                left: 324,
                top: 278,
                child: _question(2, 38, ReplyColors.gray600),
              ),
              AnimatedPositioned(
                duration: _duration,
                curve: _curve,
                left: 147,
                top: _phase == _Phase.typing ? 900 : 560,
                child: _reveal(
                  visible: _between(_Phase.key, _Phase.reply),
                  scale: _phase == _Phase.press ? .88 : 1,
                  child: const ReplyLogoTile(),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                top: 300,
                height: 260,
                child: _reveal(
                  visible: _between(_Phase.store, _Phase.logo),
                  scale: _between(_Phase.store, _Phase.logo) ? 1 : .6,
                  child: _Store(phase: _phase),
                ),
              ),
            ],
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          top: 248,
          child: _rise(
            visible: showLogo,
            offset: 24,
            child: Column(
              children: [
                const ReplyLogoTile(size: 86),
                const SizedBox(height: 39),
                Text(
                  '리뷰 답글,\n이제 키보드로 한 번에',
                  textAlign: TextAlign.center,
                  style: ReplyTextStyles.titleSBold.copyWith(
                    color: ReplyColors.black,
                  ),
                ),
                const SizedBox(height: ReplySpacing.s24),
                Text(
                  '리뷰 앱에서 Reply 키를 누르면\nAI가 답글을 바로 써 드려요',
                  textAlign: TextAlign.center,
                  style: onboardingSubtitleStyle,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _ripple() => AnimatedOpacity(
    opacity: _phase == _Phase.press ? .14 : 0,
    duration: _duration,
    curve: _curve,
    child: AnimatedScale(
      scale: _between(_Phase.press, _Phase.store) ? 1 : .05,
      duration: _duration,
      curve: _curve,
      child: const DecoratedBox(
        decoration: BoxDecoration(
          color: ReplyColors.main500,
          shape: BoxShape.circle,
        ),
        child: SizedBox.square(dimension: 900),
      ),
    ),
  );

  Widget _question(int order, double size, Color color) => _reveal(
    visible: _questions >= order && _phase.index < _Phase.press.index,
    scale: _questions >= order ? 1 : .4,
    child: Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: const BoxDecoration(
        color: _bubbleGray,
        shape: BoxShape.circle,
      ),
      child: Text(
        '?',
        textScaler: TextScaler.noScaling,
        style: TextStyle(
          color: color,
          fontSize: size / 2,
          fontWeight: FontWeight.w800,
        ),
      ),
    ),
  );

  Widget _bubble() {
    final gone = _phase.index >= _Phase.store.index;
    final pressed = _phase.index >= _Phase.press.index;
    final replied = _phase.index >= _Phase.reply.index;
    return AnimatedPositioned(
      duration: _duration,
      curve: _curve,
      left: 20,
      top: gone ? 400 : 300,
      width: 350,
      child: _reveal(
        visible: !gone,
        scale: gone ? .15 : 1,
        child: AnimatedContainer(
          duration: _duration,
          curve: _curve,
          constraints: const BoxConstraints(minHeight: 74),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          decoration: BoxDecoration(
            color: pressed ? ReplyColors.main500 : _bubbleGray,
            borderRadius: const BorderRadius.all(Radius.circular(22)),
          ),
          child: Row(
            children: [
              Flexible(
                fit: replied ? FlexFit.tight : FlexFit.loose,
                child: AnimatedDefaultTextStyle(
                  duration: _duration,
                  curve: _curve,
                  style: TextStyle(
                    fontFamily: ReplyTextStyles.family,
                    color: pressed ? ReplyColors.white : ReplyColors.black,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    height: 1.6,
                    letterSpacing: -.2,
                  ),
                  child: Text(
                    replied ? '맛있게 드셔 주셔서 감사해요!\n바삭하게 또 준비해 둘게요 :)' : _typed,
                  ),
                ),
              ),
              if (!pressed) const _Caret(),
              if (replied) const SizedBox(width: ReplySpacing.s12),
              if (replied)
                // 답글과 함께 나타나므로 첫 프레임부터 커지게 한다.
                TweenAnimationBuilder(
                  tween: Tween(begin: 0.0, end: 1.0),
                  duration: _duration,
                  curve: _curve,
                  builder: (context, value, child) => Opacity(
                    opacity: value,
                    child: Transform.scale(
                      scale: .3 + .7 * value,
                      child: child,
                    ),
                  ),
                  child: const CircleAvatar(
                    radius: 15,
                    backgroundColor: ReplyColors.white,
                    child: Icon(
                      Icons.check_rounded,
                      size: 18,
                      color: ReplyColors.main500,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 0.5초 간격으로 깜박인다. 버튼을 누르는 2.5초 시점에 사라진다.
class _Caret extends StatelessWidget {
  const _Caret();

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder(
    tween: Tween(begin: 0.0, end: 2.5),
    duration: const Duration(milliseconds: 2500),
    builder: (context, seconds, child) =>
        Opacity(opacity: seconds % 1 < .5 ? 1 : 0, child: child),
    child: Container(
      width: 2,
      height: 20,
      margin: const EdgeInsets.only(left: 2),
      color: ReplyColors.main500,
    ),
  );
}

class _Store extends StatelessWidget {
  const _Store({required this.phase});

  final _Phase phase;

  @override
  Widget build(BuildContext context) => Stack(
    clipBehavior: Clip.none,
    children: [
      Positioned(
        left: 46,
        top: 120,
        child: Transform.rotate(
          angle: -14 * math.pi / 180,
          child: const CustomPaint(
            size: Size.square(62),
            painter: _ThumbPainter(),
          ),
        ),
      ),
      Positioned(
        right: 50,
        top: 104,
        child: Transform.rotate(
          angle: 12 * math.pi / 180,
          child: const CustomPaint(
            size: Size.square(52),
            painter: _ThumbPainter(),
          ),
        ),
      ),
      const Positioned(
        left: 121,
        top: 62,
        width: 148,
        height: 134,
        child: _StoreBuilding(),
      ),
      if (phase == _Phase.hearts) const Positioned.fill(child: _Hearts()),
      Positioned(left: 0, right: 0, top: 212, child: Center(child: _likes())),
    ],
  );

  Widget _likes() => Container(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
    decoration: BoxDecoration(
      color: ReplyColors.white,
      borderRadius: ReplyRadius.r100,
      border: Border.all(color: _storeLine),
      boxShadow: const [
        BoxShadow(
          color: Color(0x0F000000),
          offset: Offset(0, 4),
          blurRadius: 12,
        ),
      ],
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      spacing: ReplySpacing.s6,
      children: [
        const CustomPaint(
          size: Size.square(16),
          painter: _HeartPainter(_heartRed),
        ),
        TweenAnimationBuilder(
          tween: IntTween(
            begin: 128,
            end: phase.index >= _Phase.hearts.index ? 152 : 128,
          ),
          duration: const Duration(seconds: 1),
          builder: (context, likes, _) => Text(
            '$likes',
            style: const TextStyle(
              color: ReplyColors.black,
              fontSize: 16,
              fontWeight: FontWeight.w800,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ),
        const Text(
          '좋아요',
          style: TextStyle(color: ReplyColors.gray600, fontSize: 12),
        ),
      ],
    ),
  );
}

class _StoreBuilding extends StatelessWidget {
  const _StoreBuilding();

  static const _window = DecoratedBox(
    decoration: BoxDecoration(
      color: _storeWindow,
      borderRadius: BorderRadius.all(Radius.circular(5)),
    ),
    child: SizedBox(width: 26, height: 20),
  );

  @override
  Widget build(BuildContext context) => Stack(
    children: [
      Positioned(
        left: 10,
        right: 10,
        top: 34,
        bottom: 0,
        child: Container(
          decoration: BoxDecoration(
            color: ReplyColors.white,
            borderRadius: const BorderRadius.all(Radius.circular(10)),
            border: Border.all(color: _storeLine, width: 2),
            boxShadow: const [
              BoxShadow(
                color: Color(0x1F4A2FE8),
                offset: Offset(0, 12),
                blurRadius: 26,
              ),
            ],
          ),
          child: const Stack(
            children: [
              Positioned(left: 14, top: 22, child: _window),
              Positioned(right: 14, top: 22, child: _window),
              Align(
                alignment: Alignment.bottomCenter,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: _storeDoor,
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(19),
                    ),
                  ),
                  child: SizedBox(width: 38, height: 50),
                ),
              ),
            ],
          ),
        ),
      ),
      Container(
        height: 42,
        decoration: const BoxDecoration(
          color: ReplyColors.main500,
          borderRadius: ReplyRadius.r12,
        ),
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < 5; i++)
              Expanded(
                child: ColoredBox(
                  color: i.isOdd ? ReplyColors.white : ReplyColors.main500,
                ),
              ),
          ],
        ),
      ),
    ],
  );
}

class _Hearts extends StatelessWidget {
  const _Hearts();

  // (x, y, 크기, 색, 지연 초)
  static const _items = [
    (110.0, 40.0, 30.0, _heartRed, 0.0),
    (175.0, 6.0, 34.0, _heartRed, .25),
    (240.0, 30.0, 26.0, _heartCoral, .5),
    (90.0, 92.0, 22.0, _heartPink, .7),
    (278.0, 84.0, 24.0, _heartCoral, .15),
    (205.0, 64.0, 18.0, _heartPink, .9),
  ];

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder(
    tween: Tween(begin: 0.0, end: 1.0),
    duration: _heartsDuration,
    builder: (context, value, _) => Stack(
      clipBehavior: Clip.none,
      children: [
        for (final (x, y, size, color, delay) in _items)
          Positioned(
            left: x,
            top: y,
            child: _heart(value - delay / 1.4, size, color),
          ),
      ],
    ),
  );

  Widget _heart(double t, double size, Color color) {
    final heart = CustomPaint(
      size: Size.square(size),
      painter: _HeartPainter(color),
    );
    if (t < 0) return heart; // 지연 중에는 제자리에 보인다.
    final move = Curves.easeOut.transform(t);
    final opacity = t < .3
        ? Curves.easeOut.transform(t / .3)
        : 1 - Curves.easeOut.transform((t - .3) / .7);
    return Opacity(
      opacity: opacity,
      child: Transform.translate(
        offset: Offset(0, 12 - 50 * move),
        child: Transform.scale(scale: .6 + .4 * move, child: heart),
      ),
    );
  }
}

/// 24×24 기준 하트.
class _HeartPainter extends CustomPainter {
  const _HeartPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    canvas.drawPath(
      Path()
        ..moveTo(12, 21)
        ..relativeCubicTo(0, 0, -7.5, -4.6, -9.6, -9.2)
        ..cubicTo(.9, 8.3, 3, 4.5, 6.7, 4.5)
        ..relativeCubicTo(2.1, 0, 3.6, 1.1, 5.3, 3)
        ..relativeCubicTo(1.7, -1.9, 3.2, -3, 5.3, -3)
        ..relativeCubicTo(3.7, 0, 5.8, 3.8, 4.3, 7.3)
        ..cubicTo(19.5, 16.4, 12, 21, 12, 21)
        ..close(),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_HeartPainter oldDelegate) => color != oldDelegate.color;
}

/// 24×24 기준 엄지.
class _ThumbPainter extends CustomPainter {
  const _ThumbPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24);
    final path = Path()
      ..moveTo(7, 10)
      ..relativeLineTo(0, 11)
      ..lineTo(3, 21)
      ..lineTo(3, 10)
      ..close()
      ..moveTo(7, 10)
      ..relativeLineTo(4, -8)
      ..relativeCubicTo(1.7, 0, 3, 1.3, 3, 3)
      ..relativeLineTo(0, 4)
      ..relativeLineTo(5.5, 0)
      ..relativeCubicTo(1.2, 0, 2.2, 1.1, 2, 2.3)
      ..relativeLineTo(-1.4, 8)
      ..relativeCubicTo(-.2, 1, -1, 1.7, -2, 1.7)
      ..lineTo(7, 21);
    canvas
      ..drawPath(path, Paint()..color = _bubbleGray)
      ..drawPath(
        path,
        Paint()
          ..color = const Color(0xFFC9CBD1)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.3
          ..strokeJoin = StrokeJoin.round,
      );
  }

  @override
  bool shouldRepaint(_ThumbPainter oldDelegate) => false;
}
