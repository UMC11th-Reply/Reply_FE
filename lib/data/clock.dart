import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 오늘 날짜가 필요한 곳에서 쓴다. 테스트에서는 고정한 날짜로 바꾼다.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// 화면에 보여 줄 오늘. 앱을 켜 둔 채 날짜가 바뀌면 다시 열 때 새로 계산한다.
final todayProvider = Provider<DateTime>((ref) {
  final clock = ref.watch(clockProvider);
  final today = DateUtils.dateOnly(clock());
  final lifecycle = AppLifecycleListener(
    onResume: () {
      if (!DateUtils.isSameDay(clock(), today)) ref.invalidateSelf();
    },
  );
  ref.onDispose(lifecycle.dispose);
  return today;
});
