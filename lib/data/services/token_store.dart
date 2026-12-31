import 'package:flutter/services.dart';

/// 재발급 토큰을 iOS Keychain에 저장한다. 네이티브 코드는 ios/Runner/AppDelegate.swift에 있다.
class TokenStore {
  const TokenStore();

  static const channel = MethodChannel('reply/token');

  Future<String?> read() => channel.invokeMethod<String>('read');

  Future<void> write(String token) => channel.invokeMethod('write', token);

  Future<void> clear() => channel.invokeMethod('clear');
}
