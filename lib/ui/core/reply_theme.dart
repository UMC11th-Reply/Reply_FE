import 'package:flutter/material.dart';

const replyPrimary = Color(0xFF4A2FE8);
const replyBackground = Color(0xFFF7F7F7);
const replyCardRadius = 16.0;

ThemeData buildReplyTheme() {
  final colors = ColorScheme.fromSeed(seedColor: replyPrimary).copyWith(
    primary: replyPrimary,
    onPrimary: Colors.white,
    surface: Colors.white,
  );
  return ThemeData(
    colorScheme: colors,
    scaffoldBackgroundColor: replyBackground,
    fontFamily: 'Pretendard',
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: Colors.white,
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
    inputDecorationTheme: InputDecorationTheme(
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(replyCardRadius),
      ),
    ),
  );
}
