import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:reply/data/services/token_store.dart';

/// 모든 테스트를 로그인하지 않은 상태로 시작한다. 서버에 보내는 요청은 바로 실패하므로,
/// 서버에서 받는 내용이 필요한 테스트는 저장소를 바꿔 넣는다.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger
      .setMockMethodCallHandler(TokenStore.channel, (_) async => null);
  await testMain();
}
