import 'package:flutter/material.dart';

import 'reply_tokens.dart';

const replyPrimary = ReplyColors.main500;
const replyBackground = ReplyColors.background;
const replyCardRadius = 16.0;

ThemeData buildReplyTheme() {
  final colors = ColorScheme.fromSeed(seedColor: replyPrimary).copyWith(
    primary: replyPrimary,
    onPrimary: ReplyColors.white,
    surface: ReplyColors.white,
    error: ReplyColors.error,
    errorContainer: ReplyColors.errorLight,
    outline: ReplyColors.gray200,
  );
  return ThemeData(
    colorScheme: colors,
    scaffoldBackgroundColor: replyBackground,
    fontFamily: ReplyTextStyles.family,
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: ReplyColors.white,
      indicatorColor: replyPrimary.withValues(alpha: 0.10),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 48),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(replyCardRadius),
        ),
      ),
    ),
    inputDecorationTheme: const InputDecorationTheme(
      border: OutlineInputBorder(borderRadius: ReplyRadius.r14),
      enabledBorder: OutlineInputBorder(
        borderRadius: ReplyRadius.r14,
        borderSide: BorderSide(color: ReplyColors.gray200),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: ReplyRadius.r14,
        borderSide: BorderSide(color: replyPrimary, width: 1.5),
      ),
    ),
  );
}
