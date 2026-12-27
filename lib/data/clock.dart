import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 오늘 날짜가 필요한 곳에서 쓴다. 테스트에서는 고정한 날짜로 바꾼다.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// 화면에 보여 줄 오늘. 앱을 켜 둔 채 자정이 지나거나, 날짜가 바뀐 뒤 앱으로 돌아오면
/// 새로 계산한다.
final todayProvider = Provider<DateTime>((ref) {
  final clock = ref.watch(clockProvider);
  final now = clock();
  final today = DateUtils.dateOnly(now);
  final midnight = Timer(
    const Duration(days: 1) -
        Duration(hours: now.hour, minutes: now.minute, seconds: now.second),
    ref.invalidateSelf,
  );
  final lifecycle = AppLifecycleListener(
    onResume: () {
      if (!DateUtils.isSameDay(clock(), today)) ref.invalidateSelf();
    },
  );
  ref
    ..onDispose(midnight.cancel)
    ..onDispose(lifecycle.dispose);
  return today;
});
