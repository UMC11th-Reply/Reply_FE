import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/reply_app.dart';
import 'data/services/keyboard_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    final license = await rootBundle.loadString(
      'assets/fonts/Pretendard-OFL.txt',
    );
    yield LicenseEntryWithLineBreaks(['Pretendard'], license);
  });
  final resumeLocation = await const KeyboardService().takeResumeLocation();
  runApp(
    ProviderScope(
      child: ReplyApp(initialLocation: resumeLocation ?? '/onboarding'),
    ),
  );
}
