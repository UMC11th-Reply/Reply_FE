import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:reply/main.dart' as app;
import 'package:reply/ui/core/reply_keyboard.dart';
import 'package:reply/ui/core/reply_theme.dart';
import 'package:reply/ui/tone/views/tone_management_screen.dart';

void main() {
  if (!kDebugMode) {
    app.main();
    return;
  }
  runApp(
    ProviderScope(
      child: MaterialApp(
        theme: buildReplyTheme(),
        debugShowCheckedModeBanner: false,
        home: const DismissKeyboardOnTap(child: ToneManagementScreen()),
      ),
    ),
  );
}
