import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:reply/main.dart' as app;
import 'package:reply/ui/core/reply_theme.dart';
import 'package:reply/ui/my/tone_management_screen.dart';

void main() {
  if (!kDebugMode) {
    app.main();
    return;
  }
  runApp(
    MaterialApp(
      theme: buildReplyTheme(),
      debugShowCheckedModeBanner: false,
      home: const ToneManagementScreen(
        acceptedReplies: [
          '맛있게 드셔 주셔서 감사해요 :)',
          '또 들러 주세요! 늘 같은 맛으로 준비할게요',
          '소중한 리뷰 감사합니다~ 다음에도 바삭하게!',
        ],
      ),
    ),
  );
}
