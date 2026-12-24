import 'package:flutter/material.dart';

/// DesignSystem / Color (53:32334).
abstract final class ReplyColors {
  static const main500 = Color(0xFF4A2FE8);
  static const main700 = Color(0xFF3418C4);
  static const main300 = Color(0xFF9A8AF8);
  static const main100 = Color(0xFFE7E2FE);
  static const main50 = Color(0xFFF5F3FF);
  static const error = Color(0xFFE5484D);
  static const errorLight = Color(0xFFFDECEC);
  static const warning = Color(0xFFF59E0B);
  static const warningLight = Color(0xFFFEF3DC);
  static const success = Color(0xFF12B76A);
  static const black = Color(0xFF1A1A1A);
  static const gray900 = Color(0xFF2E2B2C);
  static const gray800 = Color(0xFF56565B);
  static const gray600 = Color(0xFF75767B);
  static const gray400 = Color(0xFF9EA0A8);
  static const gray200 = Color(0xFFD2D3D9);
  static const gray100 = Color(0xFFEDEEF0);
  static const white = Color(0xFFFFFFFF);

  // 화면과 Bottom Navigation 원본에서 별도로 사용한 색상.
  static const background = Color(0xFFF7F7F7);
  static const navigationSelected = Color(0xFFE1E9FF);
  static const navigationForeground = Color(0xFF000000);
}

/// DesignSystem / Typo (53:32411). 자간은 Figma 백분율을 논리 픽셀로 변환한다.
abstract final class ReplyTextStyles {
  static const family = 'Pretendard';
  static const titleL = TextStyle(
    fontFamily: family,
    fontSize: 32,
    fontWeight: FontWeight.w400,
    height: 1.4,
    letterSpacing: -0.64,
  );
  static const titleLBold = TextStyle(
    fontFamily: family,
    fontSize: 32,
    fontWeight: FontWeight.w600,
    height: 1.4,
    letterSpacing: -0.64,
  );
  static const titleM = TextStyle(
    fontFamily: family,
    fontSize: 28,
    fontWeight: FontWeight.w400,
    height: 1.4,
    letterSpacing: -0.56,
  );
  static const titleMBold = TextStyle(
    fontFamily: family,
    fontSize: 28,
    fontWeight: FontWeight.w600,
    height: 1.4,
    letterSpacing: -0.56,
  );
  static const titleS = TextStyle(
    fontFamily: family,
    fontSize: 24,
    fontWeight: FontWeight.w400,
    height: 1.4,
    letterSpacing: -0.48,
  );
  static const titleSBold = TextStyle(
    fontFamily: family,
    fontSize: 24,
    fontWeight: FontWeight.w600,
    height: 1.4,
    letterSpacing: -0.48,
  );
  static const bodyL = TextStyle(
    fontFamily: family,
    fontSize: 20,
    fontWeight: FontWeight.w500,
    height: 1.5,
    letterSpacing: -0.4,
  );
  static const bodyLBold = TextStyle(
    fontFamily: family,
    fontSize: 20,
    fontWeight: FontWeight.w600,
    height: 1.5,
    letterSpacing: -0.4,
  );
  static const bodyMLBold = TextStyle(
    fontFamily: family,
    fontSize: 18,
    fontWeight: FontWeight.w600,
    height: 1.5,
    letterSpacing: -0.36,
  );
  static const bodyML = TextStyle(
    fontFamily: family,
    fontSize: 18,
    fontWeight: FontWeight.w500,
    height: 1.5,
    letterSpacing: -0.36,
  );
  static const bodyM = TextStyle(
    fontFamily: family,
    fontSize: 16,
    fontWeight: FontWeight.w400,
    height: 1.5,
    letterSpacing: -0.32,
  );
  static const bodyMBold = TextStyle(
    fontFamily: family,
    fontSize: 16,
    fontWeight: FontWeight.w600,
    height: 1.5,
    letterSpacing: -0.32,
  );
  static const bodyMMedium = TextStyle(
    fontFamily: family,
    fontSize: 16,
    fontWeight: FontWeight.w500,
    height: 1.5,
    letterSpacing: -0.32,
  );
  static const bodyMS = TextStyle(
    fontFamily: family,
    fontSize: 15,
    fontWeight: FontWeight.w500,
    height: 1.5,
    letterSpacing: -0.3,
  );
  static const bodyMSBold = TextStyle(
    fontFamily: family,
    fontSize: 15,
    fontWeight: FontWeight.w600,
    height: 1.5,
    letterSpacing: -0.3,
  );
  static const bodyS = TextStyle(
    fontFamily: family,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    height: 1.5,
    letterSpacing: -0.28,
  );
  static const bodySMedium = TextStyle(
    fontFamily: family,
    fontSize: 14,
    fontWeight: FontWeight.w500,
    height: 1.5,
    letterSpacing: -0.28,
  );
  static const bodySBold = TextStyle(
    fontFamily: family,
    fontSize: 14,
    fontWeight: FontWeight.w600,
    height: 1.5,
    letterSpacing: -0.28,
  );
  static const caption = TextStyle(
    fontFamily: family,
    fontSize: 12,
    fontWeight: FontWeight.w500,
    height: 1.5,
    letterSpacing: -0.24,
  );
  static const captionBold = TextStyle(
    fontFamily: family,
    fontSize: 12,
    fontWeight: FontWeight.w600,
    height: 1.5,
    letterSpacing: -0.24,
  );
  static const captionSmall = TextStyle(
    fontFamily: family,
    fontSize: 10,
    fontWeight: FontWeight.w400,
    height: 1.5,
    letterSpacing: -0.2,
  );
  static const captionSmallBold = TextStyle(
    fontFamily: family,
    fontSize: 10,
    fontWeight: FontWeight.w500,
    height: 1.5,
    letterSpacing: 0,
  );
}

abstract final class ReplySpacing {
  static const s2 = 2.0;
  static const s4 = 4.0;
  static const s6 = 6.0;
  static const s8 = 8.0;
  static const s10 = 10.0;
  static const s12 = 12.0;
  static const s14 = 14.0;
  static const s16 = 16.0;
  static const s18 = 18.0;
  static const s20 = 20.0;
  static const s24 = 24.0;
  static const s28 = 28.0;
}

abstract final class ReplyRadius {
  static const r4 = BorderRadius.all(Radius.circular(4));
  static const r6 = BorderRadius.all(Radius.circular(6));
  static const r12 = BorderRadius.all(Radius.circular(12));
  static const r14 = BorderRadius.all(Radius.circular(14));
  static const r16 = BorderRadius.all(Radius.circular(16));
  static const r18 = BorderRadius.all(Radius.circular(18));
  static const r20 = BorderRadius.all(Radius.circular(20));
  static const r24 = BorderRadius.all(Radius.circular(24));
  static const r100 = BorderRadius.all(Radius.circular(100));
}

abstract final class ReplyShadows {
  static const primaryButton = [
    BoxShadow(color: Color(0x404A2FE8), offset: Offset(0, 6), blurRadius: 16),
  ];
  static const bottomNavigation = [
    BoxShadow(color: Color(0x1A000000), offset: Offset(0, 3), blurRadius: 10),
  ];
}
