import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/auth_repository.dart';
import '../../data/services/social_login_service.dart';
import '../core/reply_navigation.dart';
import '../core/reply_tokens.dart';
import '../history/widgets/reply_history_widgets.dart';
import '../template/view_models/phrase_account_view_model.dart';
import 'keyboard_switch_screen.dart';
import 'onboarding_check.dart';
import 'reply_logo_tile.dart';
import 'terms_agreement_sheet.dart';

/// A105 로그인.
class LoginScreen extends ConsumerStatefulWidget {
  /// 신규 회원. [completedSteps]는 앞에서 끝낸 키보드 단계 수(0~2)다.
  const LoginScreen({
    super.key,
    required VoidCallback this.onBack,
    required this.onSignedIn,
    this.completedSteps = 2,
  }) : returning = false;

  /// 기존 회원.
  const LoginScreen.returning({super.key, required this.onSignedIn})
    : returning = true,
      onBack = null,
      completedSteps = 0;

  final bool returning;
  final int completedSteps;
  final VoidCallback? onBack;

  /// 이번에 가입했으면 true를 받는다.
  final ValueChanged<bool> onSignedIn;

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  late final AppLifecycleListener _lifecycle;

  /// 로그인하는 동안 버튼을 막는다.
  var _busy = false;

  /// 마지막으로 누른 로그인만 처리한다.
  var _attempt = 0;

  /// 카카오·Apple의 결과를 기다리는 중이다. 약관을 저장하는 동안에는 false다.
  var _waitingSocial = false;

  /// 약관을 닫았다가 다시 로그인해도 처음 가입한 회원으로 본다.
  // ponytail: 로그인 수단으로만 구분한다. 같은 수단의 다른 계정까지 나누려면 회원 번호가 필요하다.
  final _newMembers = <SocialProvider>{};

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _unlockAfterReturn);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  /// 카카오톡에서 로그인하지 않고 돌아오면 결과가 오지 않아 버튼을 다시 푼다.
  void _unlockAfterReturn() {
    if (!_waitingSocial) return;
    final attempt = _attempt;
    Timer(const Duration(seconds: 3), () {
      if (mounted && _waitingSocial && attempt == _attempt) {
        setState(() => _busy = false);
      }
    });
  }

  Future<void> _signIn(SocialProvider provider) async {
    if (_busy) return;
    final attempt = ++_attempt;
    setState(() => _busy = _waitingSocial = true);
    final auth = ref.read(authRepositoryProvider);
    try {
      final login = await auth.signIn(provider);
      if (login == null || !mounted || attempt != _attempt) return;
      // 결과가 늦어 버튼이 풀렸어도 로그인이 끝날 때까지 다시 막는다.
      setState(() {
        _busy = true;
        _waitingSocial = false;
      });
      if (login.isNewMember) _newMembers.add(provider);
      if (!login.requiredTermsAgreed) {
        final agreed = await showTermsAgreement(context);
        if (agreed == null) return;
        await auth.agreeToTerms(login, agreed);
        // 저장하는 동안 화면을 나갔으면 로그인을 그만둔 것으로 본다.
        if (!mounted) return;
      }
      await ref.read(phraseAccountProvider.notifier).logIn(login);
      if (mounted) widget.onSignedIn(_newMembers.contains(provider));
    } catch (_) {
      if (mounted && attempt == _attempt) {
        showReplyToast(context, '로그인하지 못했어요. 다시 시도해 주세요.');
      }
    } finally {
      if (mounted && attempt == _attempt) {
        setState(() => _busy = _waitingSocial = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: DecoratedBox(
      decoration: widget.returning ? const BoxDecoration() : onboardingGradient,
      child: SafeArea(
        minimum: const EdgeInsets.only(bottom: 34),
        child: Column(
          children: [
            if (widget.onBack case final onBack?)
              ReplyTopBar(title: '로그인', onBack: onBack),
            Expanded(
              child: widget.returning
                  ? const _WelcomeBack()
                  : _Checklist(completedSteps: widget.completedSteps),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                spacing: ReplySpacing.s12,
                children: [
                  _SocialButton(
                    label: 'Apple로 계속하기',
                    icon: const Icon(Icons.apple, size: 20),
                    background: Colors.black,
                    pressed: const Color(0xFF383838),
                    foreground: ReplyColors.white,
                    onPressed: () => _signIn(SocialProvider.apple),
                  ),
                  _SocialButton(
                    label: '카카오로 계속하기',
                    icon: Image.asset(
                      'assets/ui/kakao.png',
                      width: 20,
                      height: 20,
                      excludeFromSemantics: true,
                    ),
                    background: const Color(0xFFFEE500),
                    pressed: const Color(0xFFEDD400),
                    foreground: Colors.black,
                    onPressed: () => _signIn(SocialProvider.kakao),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _Checklist extends StatelessWidget {
  const _Checklist({required this.completedSteps});

  final int completedSteps;

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
    children: [
      Text(
        '마지막으로,\n로그인 후 Reply에 접속해주세요!',
        style: ReplyTextStyles.titleSBold.copyWith(color: ReplyColors.black),
      ),
      const SizedBox(height: 36),
      _step('Reply 키보드 추가하기', done: completedSteps >= 1),
      _step('Reply 키보드로 바꾸기', done: completedSteps >= 2),
      _step('로그인하고 시작하기', current: true),
    ],
  );

  /// 건너뛴 단계는 완료로 표시하지 않는다.
  Widget _step(
    String label, {
    bool done = false,
    bool current = false,
  }) => Container(
    constraints: const BoxConstraints(minHeight: 48),
    child: Row(
      spacing: ReplySpacing.s12,
      children: [
        if (done)
          const OnboardingCheck.done()
        else
          SizedBox.square(
            dimension: 24,
            child: Center(
              child: Container(
                width: 22,
                height: 22,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: current ? ReplyColors.main500 : ReplyColors.gray200,
                    width: 1.5,
                  ),
                ),
                child: current
                    ? const DecoratedBox(
                        decoration: BoxDecoration(
                          color: ReplyColors.main500,
                          shape: BoxShape.circle,
                        ),
                        child: SizedBox.square(dimension: 8),
                      )
                    : null,
              ),
            ),
          ),
        Expanded(
          child: Text(
            label,
            style: current
                ? ReplyTextStyles.bodyMBold.copyWith(color: ReplyColors.black)
                : ReplyTextStyles.bodyM.copyWith(color: ReplyColors.gray400),
          ),
        ),
        if (done || current)
          Text(
            done ? '완료' : '지금',
            style: ReplyTextStyles.caption.copyWith(
              color: done ? ReplyColors.gray400 : ReplyColors.main500,
            ),
          ),
      ],
    ),
  );
}

class _WelcomeBack extends StatelessWidget {
  const _WelcomeBack();

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 48, 24, 24),
      child: Column(
        children: [
          const ReplyLogoTile(size: 86),
          const SizedBox(height: 39),
          Text(
            '다시 오신 걸 환영해요!',
            textAlign: TextAlign.center,
            style: ReplyTextStyles.titleSBold.copyWith(
              color: ReplyColors.black,
            ),
          ),
          const SizedBox(height: ReplySpacing.s8),
          Text(
            '기존에 쓰던 계정으로 로그인해 주세요',
            textAlign: TextAlign.center,
            style: onboardingSubtitleStyle,
          ),
        ],
      ),
    ),
  );
}

class _SocialButton extends StatelessWidget {
  const _SocialButton({
    required this.label,
    required this.icon,
    required this.background,
    required this.pressed,
    required this.foreground,
    required this.onPressed,
  });

  final String label;
  final Widget icon;
  final Color background;
  final Color pressed;
  final Color foreground;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: TextButton.icon(
      onPressed: onPressed,
      icon: icon,
      label: Text(label),
      style:
          TextButton.styleFrom(
            minimumSize: const Size(0, 56),
            overlayColor: Colors.transparent,
            foregroundColor: foreground,
            iconColor: foreground,
            textStyle: ReplyTextStyles.bodyMLBold,
            shape: const RoundedRectangleBorder(borderRadius: ReplyRadius.r16),
          ).copyWith(
            backgroundColor: WidgetStateProperty.resolveWith(
              (states) =>
                  states.contains(WidgetState.pressed) ? pressed : background,
            ),
          ),
    ),
  );
}
