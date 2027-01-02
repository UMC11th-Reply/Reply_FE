import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/api_client.dart';
import '../services/social_login_service.dart';
import '../services/token_store.dart';

typedef LoginResult = ({
  String accessToken,
  String refreshToken,
  bool isNewMember,
  bool requiredTermsAgreed,
});

/// 저장된 로그인이 없거나 30일이 지나 다시 로그인해야 한다.
class SignedOutException implements Exception {
  const SignedOutException();
}

/// 로그인 상태를 관리한다.
///
/// 토큰은 키보드와 함께 쓰는 Keychain에 둔다. 키보드가 먼저 재발급해 바꿀 수 있다.
class AuthRepository {
  /// [_dio]는 로그인 토큰을 붙이지 않는 통신이다.
  AuthRepository(this._dio, this._social);

  static const _store = TokenStore();

  final Dio _dio;
  final SocialLoginService _social;

  /// 쓰는 도중 로그인이 만료되면 부른다.
  VoidCallback? onExpired;

  String? _accessToken;
  Future<String>? _reissuing;

  Future<bool> hasSession() async => await _store.read() != null;

  /// 사용자가 로그인 창을 닫으면 null이다. [start]를 불러야 로그인이 유지된다.
  Future<LoginResult?> signIn(SocialProvider provider) async {
    final credential = await _social.request(provider);
    if (credential == null) return null;
    final data = await _post('/api/v1/auth/social-login', {
      'provider': provider.name.toUpperCase(),
      'idToken': credential.idToken,
      'authorizationCode': credential.authorizationCode,
      'nonce': credential.nonce,
    });
    return (
      accessToken: data['accessToken'] as String,
      refreshToken: data['refreshToken'] as String,
      isNewMember: data['isNewMember'] as bool,
      requiredTermsAgreed: data['requiredTermsAgreed'] as bool,
    );
  }

  /// 약관 창에서 고른 값을 저장한다. [agreed]는 동의한 약관의 종류(SERVICE 등)다.
  Future<void> agreeToTerms(LoginResult login, Set<String> agreed) async {
    final active = await _send(
      'GET',
      '/api/v1/terms/active',
      accessToken: login.accessToken,
    );
    await _post('/api/v1/members/me/terms-agreements', {
      'agreements': [
        for (final terms in active['items'] as List)
          {'termsId': terms['id'], 'agreed': agreed.contains(terms['type'])},
      ],
    }, accessToken: login.accessToken);
  }

  Future<void> start(LoginResult login) async {
    await _store.write(
      accessToken: login.accessToken,
      refreshToken: login.refreshToken,
    );
    _accessToken = login.accessToken;
  }

  /// 서버에 보낼 토큰. 서버가 거절한 토큰을 [rejected]로 넘기면 새로 받는다.
  Future<String> accessToken({String? rejected}) async {
    final current = _accessToken;
    if (current != null && current != rejected) return current;
    // 재발급 토큰은 한 번만 쓸 수 있어 동시에 온 요청은 결과를 함께 쓴다.
    return _reissuing ??= _reissue().whenComplete(() => _reissuing = null);
  }

  Future<String> _reissue() async {
    final refreshToken = (await _store.read())?.refreshToken;
    if (refreshToken == null) throw const SignedOutException();
    try {
      final data = await _post('/api/v1/auth/token/reissue', {
        'refreshToken': refreshToken,
      });
      final accessToken = data['accessToken'] as String;
      await _store.write(
        accessToken: accessToken,
        refreshToken: data['refreshToken'] as String,
      );
      return _accessToken = accessToken;
    } on DioException catch (error) {
      // 인터넷이나 서버 문제로는 로그아웃하지 않는다.
      if (error.response?.statusCode != 401) rethrow;
      final reissued = await _reissuedElsewhere(refreshToken);
      if (reissued != null) return _accessToken = reissued;
      await _clear();
      onExpired?.call();
      throw const SignedOutException();
    }
  }

  /// 키보드가 [refreshToken]을 먼저 썼으면 키보드가 저장한 새 accessToken을 돌려준다.
  Future<String?> _reissuedElsewhere(String refreshToken) async {
    // ponytail: 키보드가 응답을 받아 저장할 때까지 1초만 기다린다. 더 늦으면 다시 로그인해야 한다.
    for (final wait in const [Duration.zero, Duration(seconds: 1)]) {
      await Future<void>.delayed(wait);
      final saved = await _store.read();
      if (saved?.refreshToken != refreshToken) return saved?.accessToken;
    }
    return null;
  }

  /// 기기에서 바로 로그아웃하고, 서버의 토큰은 뒤에서 지운다.
  Future<void> logout() async {
    try {
      await _reissuing;
    } catch (_) {
      // 재발급에 실패해도 로그아웃한다.
    }
    final saved = await _store.read();
    await _clear();
    if (saved != null) unawaited(_revoke(saved));
  }

  Future<void> _clear() async {
    _accessToken = null;
    await _store.clear();
  }

  Future<void> _revoke(LoginTokens saved) async {
    Future<void> send(String access, String refresh) => _post(
      '/api/v1/auth/logout',
      {'refreshToken': refresh},
      accessToken: access,
    );
    try {
      try {
        return await send(saved.accessToken, saved.refreshToken);
      } on DioException catch (error) {
        if (error.response?.statusCode != 401) rethrow;
      }
      final data = await _post('/api/v1/auth/token/reissue', {
        'refreshToken': saved.refreshToken,
      });
      await send(data['accessToken'] as String, data['refreshToken'] as String);
    } catch (_) {
      // ponytail: 실패하면 서버의 토큰은 30일 뒤 만료된다. 기기에서는 이미 지웠다.
    }
  }

  Future<Map<String, dynamic>> _post(
    String path,
    Map<String, dynamic> body, {
    String? accessToken,
  }) => _send('POST', path, body: body, accessToken: accessToken);

  Future<Map<String, dynamic>> _send(
    String method,
    String path, {
    Map<String, dynamic>? body,
    String? accessToken,
  }) async {
    final response = await _dio.request<Map<String, dynamic>>(
      path,
      data: body,
      options: Options(
        method: method,
        headers: {
          if (accessToken != null) 'Authorization': 'Bearer $accessToken',
        },
      ),
    );
    return response.data!['data'] as Map<String, dynamic>? ?? const {};
  }
}

final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => AuthRepository(createDio(), SocialLoginService()),
);
