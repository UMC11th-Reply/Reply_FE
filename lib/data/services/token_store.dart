import 'package:flutter/services.dart';

typedef LoginTokens = ({String accessToken, String refreshToken});

/// 로그인 토큰을 키보드와 함께 쓰는 iOS Keychain에 저장한다.
/// 네이티브 코드는 ios/Runner/AppDelegate.swift와 ios/Shared/LoginTokenStore.swift에 있다.
class TokenStore {
  const TokenStore();

  static const channel = MethodChannel('reply/token');

  Future<LoginTokens?> read() async {
    final value = await channel.invokeMapMethod<String, String>('read');
    if (value == null) return null;
    return (
      accessToken: value['accessToken']!,
      refreshToken: value['refreshToken']!,
    );
  }

  Future<void> write({
    required String accessToken,
    required String refreshToken,
  }) => channel.invokeMethod('write', {
    'accessToken': accessToken,
    'refreshToken': refreshToken,
  });

  Future<void> clear() => channel.invokeMethod('clear');
}
