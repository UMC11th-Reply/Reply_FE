import 'package:flutter/material.dart';

import '../../data/services/keyboard_service.dart';
import '../core/reply_buttons.dart';
import '../core/reply_navigation.dart';
import '../core/reply_tokens.dart';
import 'keyboard_guide_screen.dart';
import 'reply_logo_tile.dart';

/// A104·A105 화면 위쪽의 옅은 보라 배경.
const onboardingGradient = BoxDecoration(
  gradient: LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    stops: [0, .5],
    colors: [Color(0xFFEDE9FE), ReplyColors.white],
  ),
);

/// A104 키보드 전환 안내. [다음]을 누르면 준비 완료 모달을 띄운다.
class KeyboardSwitchScreen extends StatefulWidget {
  const KeyboardSwitchScreen({
    super.key,
    required this.onBack,
    required this.onDone,
  });

  final VoidCallback onBack;

  /// Reply 키보드로 바꿨으면 true를 받는다.
  final ValueChanged<bool> onDone;

  @override
  State<KeyboardSwitchScreen> createState() => _KeyboardSwitchScreenState();
}

class _KeyboardSwitchScreenState extends State<KeyboardSwitchScreen> {
  static const _keyboard = KeyboardService();

  final _focus = FocusNode();
  var _shown = false; // 다른 키보드가 올라온 적이 있다.
  var _isReply = false;
  var _switched = false; // Reply 키보드가 한 번이라도 올라왔다.

  @override
  void initState() {
    super.initState();
    _keyboard.listen(_onKeyboard);
  }

  @override
  void dispose() {
    _keyboard.listen(null);
    _focus.dispose();
    super.dispose();
  }

  void _onKeyboard({required bool isReply, required bool shown}) {
    if (!mounted || !_focus.hasFocus) return;
    if (isReply) {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
    } else if (!shown && _shown && !_isReply) {
      // 짧게 누르면 목록 없이 다음 키보드로 넘어간다.
      showOnboardingToast(context, '조금 더 길게 눌러 주세요', bottom: 132);
    }
    setState(() {
      _shown |= !isReply && (shown || _isReply);
      _isReply = isReply;
      _switched |= isReply;
    });
  }

  Future<void> _next() async {
    _focus.unfocus();
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    final start = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const _ReadyDialog(),
    );
    if (mounted && start == true) widget.onDone(_switched);
  }

  @override
  Widget build(BuildContext context) {
    final titleStyle = ReplyTextStyles.titleSBold.copyWith(
      color: ReplyColors.black,
    );
    final keyboardVisible = MediaQuery.viewInsetsOf(context).bottom > 0;
    return Scaffold(
      body: DecoratedBox(
        decoration: onboardingGradient,
        child: SafeArea(
          minimum: EdgeInsets.only(bottom: keyboardVisible ? 0 : 30),
          child: Column(
            children: [
              ReplyTopBar(title: '키보드 교체', onBack: widget.onBack),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text.rich(
                        TextSpan(
                          text: '모든 준비를 마쳤다면,\n',
                          children: [
                            TextSpan(
                              text: 'Reply 키보드',
                              style: titleStyle.copyWith(
                                color: ReplyColors.main700,
                              ),
                            ),
                            const TextSpan(text: '로\n바꿔 볼까요?'),
                          ],
                        ),
                        style: titleStyle,
                      ),
                      const SizedBox(height: ReplySpacing.s8),
                      Text(
                        '아래 칸을 누른 뒤 지구본을 길게 눌러 주세요',
                        style: onboardingSubtitleStyle,
                      ),
                      const SizedBox(height: ReplySpacing.s28),
                      TextField(
                        focusNode: _focus,
                        style: ReplyTextStyles.bodyM,
                        decoration: const InputDecoration(
                          filled: true,
                          fillColor: ReplyColors.white,
                          contentPadding: EdgeInsets.all(ReplySpacing.s16),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(
                  16,
                  0,
                  16,
                  keyboardVisible ? ReplySpacing.s12 : 0,
                ),
                child: SizedBox(
                  width: double.infinity,
                  child: ReplyButton.purple(label: '다음', onPressed: _next),
                ),
              ),
              // 앱은 시스템 키보드 위에 그릴 수 없어 지구본 바로 위쪽에서 가리킨다.
              if (keyboardVisible && !_isReply)
                const Padding(
                  padding: EdgeInsets.fromLTRB(12, 0, 12, 4),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: OnboardingTip(
                      message: '지구본을 길게 눌러 Reply를 골라 주세요',
                      arrow: 24,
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

class _ReadyDialog extends StatelessWidget {
  const _ReadyDialog();

  @override
  Widget build(BuildContext context) => Dialog(
    backgroundColor: ReplyColors.white,
    elevation: 0,
    insetPadding: const EdgeInsets.all(ReplySpacing.s16),
    constraints: const BoxConstraints(maxWidth: 320),
    shape: const RoundedRectangleBorder(borderRadius: ReplyRadius.r24),
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 42, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const ReplyLogoTile(size: 56),
          const SizedBox(height: ReplySpacing.s28),
          Text(
            '모든 준비가 끝났어요!',
            textAlign: TextAlign.center,
            style: ReplyTextStyles.titleSBold.copyWith(
              color: ReplyColors.black,
            ),
          ),
          const SizedBox(height: ReplySpacing.s6),
          Text(
            '이제 리뷰 앱 답글 칸에서\nReply 키보드를 쓸 수 있어요',
            textAlign: TextAlign.center,
            style: onboardingSubtitleStyle,
          ),
          const SizedBox(height: ReplySpacing.s28),
          SizedBox(
            width: double.infinity,
            child: ReplyButton.purple(
              label: '로그인하고 시작하기',
              onPressed: () => Navigator.of(context).pop(true),
            ),
          ),
        ],
      ),
    ),
  );
}
