import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:kakao_flutter_sdk_user/kakao_flutter_sdk_user.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';

/// 이름은 서버의 provider 값과 같다.
enum SocialProvider { apple, kakao }

/// Apple·카카오가 준 로그인 증명. 서버가 진짜인지 확인한다.
typedef SocialCredential = ({
  String idToken,
  String? authorizationCode,
  String nonce,
});

/// 카카오 네이티브 앱 키. ios/Runner/Info.plist의 URL 스킴(kakao + 키)과 같아야 한다.
const _kakaoAppKey = '8b806520c4252f4547b10b60bd0d3694';

class SocialLoginService {
  late final _kakaoReady = KakaoSdk.init(nativeAppKey: _kakaoAppKey);

  /// 사용자가 로그인 창을 닫으면 null이다.
  Future<SocialCredential?> request(SocialProvider provider) {
    final random = Random.secure();
    final nonce = base64Url
        .encode(List.generate(32, (_) => random.nextInt(256)))
        .replaceAll('=', '');
    return switch (provider) {
      SocialProvider.apple => _apple(nonce),
      SocialProvider.kakao => _kakao(nonce),
    };
  }

  Future<SocialCredential?> _apple(String nonce) async {
    try {
      final credential = await SignInWithApple.getAppleIDCredential(
        scopes: const [],
        nonce: sha256.convert(utf8.encode(nonce)).toString(),
      );
      return (
        idToken: credential.identityToken!,
        authorizationCode: credential.authorizationCode,
        nonce: nonce,
      );
    } on SignInWithAppleAuthorizationException catch (error) {
      if (error.code == AuthorizationErrorCode.canceled) return null;
      rethrow;
    }
  }

  Future<SocialCredential?> _kakao(String nonce) async {
    await _kakaoReady;
    try {
      final token = await _kakaoToken(nonce);
      // 카카오 앱 설정에서 OpenID Connect를 켜야 idToken이 온다.
      return (idToken: token.idToken!, authorizationCode: null, nonce: nonce);
    } on PlatformException catch (error) {
      if (error.code == 'CANCELED') return null;
      rethrow;
    } on KakaoAuthException catch (error) {
      if (error.error == AuthErrorCause.accessDenied) return null;
      rethrow;
    }
  }

  Future<OAuthToken> _kakaoToken(String nonce) async {
    final user = UserApi.instance;
    if (await isKakaoTalkInstalled()) {
      try {
        return await user.loginWithKakaoTalk(nonce: nonce);
      } on PlatformException catch (error) {
        if (error.code == 'CANCELED') rethrow;
        // 카카오톡이 열리지 않으면 카카오계정으로 로그인한다.
      }
    }
    return user.loginWithKakaoAccount(nonce: nonce);
  }
}
