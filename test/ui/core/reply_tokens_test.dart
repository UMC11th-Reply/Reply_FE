import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reply/ui/core/reply_theme.dart';
import 'package:reply/ui/core/reply_tokens.dart';

void main() {
  test('Color 18개와 기존 테마의 공개 값이 유지된다', () {
    final palette = {
      ReplyColors.main500: 0xFF4A2FE8,
      ReplyColors.main700: 0xFF3418C4,
      ReplyColors.main300: 0xFF9A8AF8,
      ReplyColors.main100: 0xFFE7E2FE,
      ReplyColors.main50: 0xFFF5F3FF,
      ReplyColors.error: 0xFFE5484D,
      ReplyColors.errorLight: 0xFFFDECEC,
      ReplyColors.warning: 0xFFF59E0B,
      ReplyColors.warningLight: 0xFFFEF3DC,
      ReplyColors.success: 0xFF12B76A,
      ReplyColors.black: 0xFF1A1A1A,
      ReplyColors.gray900: 0xFF2E2B2C,
      ReplyColors.gray800: 0xFF56565B,
      ReplyColors.gray600: 0xFF75767B,
      ReplyColors.gray400: 0xFF9EA0A8,
      ReplyColors.gray200: 0xFFD2D3D9,
      ReplyColors.gray100: 0xFFEDEEF0,
      ReplyColors.white: 0xFFFFFFFF,
    };
    expect(palette, hasLength(18));
    palette.forEach((color, argb) => expect(color.toARGB32(), argb));
    final theme = buildReplyTheme();
    expect(theme.colorScheme.primary, replyPrimary);
    expect(replyPrimary, ReplyColors.main500);
    expect(theme.scaffoldBackgroundColor, replyBackground);
    expect(replyBackground, const Color(0xFFF7F7F7));
    expect(ReplyRadius.r16.topLeft.x, replyCardRadius);
  });

  test('Typo 22개의 크기, 굵기, 행간과 자간이 원본과 일치한다', () {
    const styles = [
      (ReplyTextStyles.titleL, 32, 400, 1.4, -0.64),
      (ReplyTextStyles.titleLBold, 32, 600, 1.4, -0.64),
      (ReplyTextStyles.titleM, 28, 400, 1.4, -0.56),
      (ReplyTextStyles.titleMBold, 28, 600, 1.4, -0.56),
      (ReplyTextStyles.titleS, 24, 400, 1.4, -0.48),
      (ReplyTextStyles.titleSBold, 24, 600, 1.4, -0.48),
      (ReplyTextStyles.bodyL, 20, 500, 1.5, -0.4),
      (ReplyTextStyles.bodyLBold, 20, 600, 1.5, -0.4),
      (ReplyTextStyles.bodyMLBold, 18, 600, 1.5, -0.36),
      (ReplyTextStyles.bodyML, 18, 500, 1.5, -0.36),
      (ReplyTextStyles.bodyM, 16, 400, 1.5, -0.32),
      (ReplyTextStyles.bodyMBold, 16, 600, 1.5, -0.32),
      (ReplyTextStyles.bodyMMedium, 16, 500, 1.5, -0.32),
      (ReplyTextStyles.bodyMS, 15, 500, 1.5, -0.3),
      (ReplyTextStyles.bodyMSBold, 15, 600, 1.5, -0.3),
      (ReplyTextStyles.bodyS, 14, 400, 1.5, -0.28),
      (ReplyTextStyles.bodySMedium, 14, 500, 1.5, -0.28),
      (ReplyTextStyles.bodySBold, 14, 600, 1.5, -0.28),
      (ReplyTextStyles.caption, 12, 500, 1.5, -0.24),
      (ReplyTextStyles.captionBold, 12, 600, 1.5, -0.24),
      (ReplyTextStyles.captionSmall, 10, 400, 1.5, -0.2),
      (ReplyTextStyles.captionSmallBold, 10, 500, 1.5, 0),
    ];
    for (final (style, size, weight, height, spacing) in styles) {
      expect(style.fontFamily, 'Pretendard');
      expect(style.fontSize, size);
      expect(style.fontWeight?.value, weight);
      expect(style.height, height);
      expect(style.letterSpacing, spacing);
    }
  });
}
