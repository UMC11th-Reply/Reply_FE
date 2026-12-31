import 'dart:async';

import 'package:dio/dio.dart';
import 'package:reply/data/repositories/auth_repository.dart';
import 'package:reply/data/services/social_login_service.dart';

LoginResult loginResult({required bool isNew, required bool agreed}) => (
  accessToken: 'access',
  refreshToken: 'refresh',
  isNewMember: isNew,
  requiredTermsAgreed: agreed,
);

/// 처음 가입해 약관에 동의하지 않은 회원으로 로그인한다.
class FakeAuthRepository extends AuthRepository {
  FakeAuthRepository() : super(Dio(), SocialLoginService());

  LoginResult? result = loginResult(isNew: true, agreed: false);
  Object? error;
  Completer<void>? gate;
  final requested = <SocialProvider>[];
  final started = <LoginResult>[];
  var logouts = 0;

  @override
  Future<LoginResult?> signIn(SocialProvider provider) async {
    requested.add(provider);
    final result = this.result;
    await gate?.future;
    if (error case final error?) throw error;
    return result;
  }

  @override
  Future<void> start(LoginResult login) async => started.add(login);

  @override
  Future<void> logout() async => logouts++;
}
