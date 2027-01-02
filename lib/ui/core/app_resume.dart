import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 앱으로 돌아올 때마다 바뀐다.
final appResumeProvider = NotifierProvider<AppResume, int>(AppResume.new);

class AppResume extends Notifier<int> {
  @override
  int build() {
    final lifecycle = AppLifecycleListener(onResume: () => state++);
    ref.onDispose(lifecycle.dispose);
    return 0;
  }
}
