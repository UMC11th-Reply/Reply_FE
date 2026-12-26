import 'package:flutter/material.dart';

import '../core/reply_tokens.dart';

/// 온보딩 화면의 제목 아래 설명.
final onboardingSubtitleStyle = ReplyTextStyles.bodyM.copyWith(
  color: ReplyColors.gray600,
);

/// 스플래시·준비 완료·기존 회원 로그인에서 함께 쓰는 앱 아이콘 타일.
class ReplyLogoTile extends StatelessWidget {
  const ReplyLogoTile({super.key, this.size = 96});

  final double size;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(size * .29),
      boxShadow: const [
        BoxShadow(
          color: Color(0x1A000000),
          offset: Offset(0, 8),
          blurRadius: 20,
        ),
      ],
    ),
    child: Image.asset(
      'assets/ui/splash_logo.png',
      width: size,
      height: size * .97,
      excludeFromSemantics: true,
    ),
  );
}
