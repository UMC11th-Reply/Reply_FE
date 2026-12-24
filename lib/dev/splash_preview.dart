import 'package:flutter/material.dart';
import 'package:reply/ui/core/reply_theme.dart';
import 'package:reply/ui/onboarding/splash_screen.dart';

/// 스플래시만 실행한다. 버튼을 누르면 처음부터 다시 재생한다.
void main() => runApp(const _SplashPreview());

class _SplashPreview extends StatefulWidget {
  const _SplashPreview();

  @override
  State<_SplashPreview> createState() => _SplashPreviewState();
}

class _SplashPreviewState extends State<_SplashPreview> {
  var _run = 0;

  void _replay() => setState(() => _run++);

  @override
  Widget build(BuildContext context) => MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: buildReplyTheme(),
    home: SplashScreen(key: ValueKey(_run), onStart: _replay, onLogin: _replay),
  );
}
