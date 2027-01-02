import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reply/data/repositories/auth_repository.dart';
import 'package:reply/data/services/api_client.dart';
import 'package:reply/data/services/social_login_service.dart';
import 'package:reply/data/services/token_store.dart';

import 'auth_support.dart';

/// 재발급할 때마다 두 토큰을 바꾸고, 이전 토큰은 거절하는 서버.
class _Server implements HttpClientAdapter {
  var number = 1;
  var expired = false;
  var offline = false;
  var signedOut = false;
  final calls = <String>[];
  void Function()? onReissue;
  Map<String, dynamic>? loginBody;
  Map<String, dynamic>? termsBody;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    calls.add(options.path);
    await Future<void>.delayed(const Duration(milliseconds: 1));
    if (offline) {
      throw DioException.connectionError(
        requestOptions: options,
        reason: 'offline',
      );
    }
    final body = options.data as Map<String, dynamic>?;
    final authorized =
        !expired && options.headers['Authorization'] == 'Bearer a$number';
    switch (options.path) {
      case '/api/v1/auth/social-login':
        loginBody = body;
        return _reply(200, {
          ..._tokens,
          'isNewMember': true,
          'requiredTermsAgreed': false,
        });
      case '/api/v1/terms/active':
        return _reply(authorized ? 200 : 401, const {
          'items': [
            {'id': 4, 'type': 'SERVICE', 'required': true},
            {'id': 5, 'type': 'PRIVACY', 'required': true},
            {'id': 6, 'type': 'MARKETING', 'required': false},
          ],
        });
      case '/api/v1/members/me/terms-agreements':
        termsBody = body;
        return _reply(authorized ? 200 : 401, const {
          'requiredTermsAgreed': true,
        });
      case '/api/v1/auth/token/reissue':
        onReissue?.call();
        if (signedOut || body!['refreshToken'] != 'r$number') {
          return _reply(401, null);
        }
        number++;
        expired = false;
        return _reply(200, _tokens);
      case '/api/v1/auth/logout':
        if (!authorized) return _reply(401, null);
        signedOut = body!['refreshToken'] == 'r$number';
        return _reply(200, null);
      default:
        return _reply(authorized ? 200 : 401, const {'ok': true});
    }
  }

  Map<String, dynamic> get _tokens => {
    'accessToken': 'a$number',
    'refreshToken': 'r$number',
  };

  ResponseBody _reply(int status, Object? data) => ResponseBody.fromString(
    jsonEncode({'data': data}),
    status,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );

  @override
  void close({bool force = false}) {}
}

class _Social extends SocialLoginService {
  SocialCredential? credential = (
    idToken: 'id',
    authorizationCode: null,
    nonce: 'n',
  );

  @override
  Future<SocialCredential?> request(SocialProvider provider) async =>
      credential;
}

void main() {
  late _Server server;
  late _Social social;
  late AuthRepository auth;
  late Dio api;
  late int expirations;

  AuthRepository open() => AuthRepository(
    Dio(BaseOptions(baseUrl: 'https://test'))..httpClientAdapter = server,
    social,
  )..onExpired = () => expirations++;

  setUp(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    Object? saved;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(TokenStore.channel, (call) async {
          switch (call.method) {
            case 'write':
              saved = call.arguments;
            case 'clear':
              saved = null;
          }
          return saved;
        });
    expirations = 0;
    server = _Server();
    social = _Social();
    auth = open();
    api = Dio(BaseOptions(baseUrl: 'https://test'))..httpClientAdapter = server;
    api.interceptors.add(AuthInterceptor(auth, api));
  });

  Future<void> signIn() async =>
      auth.start((await auth.signIn(SocialProvider.kakao))!);

  test('로그인 증명을 보내고, start를 불러야 로그인이 유지된다', () async {
    final login = await auth.signIn(SocialProvider.kakao);
    expect(server.loginBody, {
      'provider': 'KAKAO',
      'idToken': 'id',
      'authorizationCode': null,
      'nonce': 'n',
    });
    expect(login!.isNewMember, isTrue);
    expect(await auth.hasSession(), isFalse);
    await auth.start(login);
    expect(await open().hasSession(), isTrue);
  });

  test('시행 중인 약관마다 동의 여부를 보낸다', () async {
    final login = await auth.signIn(SocialProvider.kakao);
    await auth.agreeToTerms(login!, {'SERVICE', 'PRIVACY'});
    expect(server.termsBody, {
      'agreements': [
        {'termsId': 4, 'agreed': true},
        {'termsId': 5, 'agreed': true},
        {'termsId': 6, 'agreed': false},
      ],
    });
  });

  test('로그인 창을 닫으면 서버에 보내지 않는다', () async {
    social.credential = null;
    expect(await auth.signIn(SocialProvider.apple), isNull);
    expect(server.calls, isEmpty);
  });

  test('토큰이 만료되면 동시에 온 요청도 한 번만 재발급하고 다시 보낸다', () async {
    await signIn();
    server.expired = true;
    final responses = await Future.wait([
      for (var i = 0; i < 3; i++) api.get<dynamic>('/api/v1/thing'),
    ]);
    expect(responses.map((response) => response.statusCode), [200, 200, 200]);
    expect(
      server.calls.where((path) => path.endsWith('reissue')),
      hasLength(1),
    );
  });

  test('앱을 다시 켜면 저장한 토큰으로 이어간다', () async {
    await signIn();
    final reopened = open();
    expect(await reopened.accessToken(), 'a2');
    expect(await reopened.accessToken(), 'a2');
    expect(server.number, 2);
  });

  test('재발급이 거절되면 로그아웃하고 알린다', () async {
    await signIn();
    server
      ..expired = true
      ..signedOut = true;
    await expectLater(
      api.get<dynamic>('/api/v1/thing'),
      throwsA(
        isA<DioException>().having(
          (error) => error.error,
          'error',
          isA<SignedOutException>(),
        ),
      ),
    );
    expect(expirations, 1);
    expect(await auth.hasSession(), isFalse);
  });

  for (final delay in [0, 300]) {
    test('키보드가 먼저 재발급했으면 로그아웃하지 않는다 (${delay}ms 뒤 저장)', () async {
      await signIn();
      server.number = 2;
      Future<void> keyboardSaves() =>
          const TokenStore().write(accessToken: 'a2', refreshToken: 'r2');
      // 앱이 이전 토큰을 읽은 뒤에 키보드가 새 토큰을 저장한다.
      server.onReissue = () =>
          Future<void>.delayed(Duration(milliseconds: delay), keyboardSaves);
      expect((await api.get<dynamic>('/api/v1/thing')).statusCode, 200);
      expect(expirations, 0);
      expect((await const TokenStore().read())!.refreshToken, 'r2');
    });
  }

  test('인터넷이 끊겨 재발급하지 못하면 로그인을 유지한다', () async {
    await signIn();
    server.offline = true;
    await expectLater(open().accessToken(), throwsA(isA<DioException>()));
    expect(await auth.hasSession(), isTrue);
    expect(expirations, 0);
  });

  for (final expired in [false, true]) {
    test('로그아웃하면 기기와 서버의 토큰을 지운다 (토큰 만료: $expired)', () async {
      await signIn();
      server.expired = expired;
      await auth.logout();
      expect(await auth.hasSession(), isFalse);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(server.signedOut, isTrue);
      expect(await auth.hasSession(), isFalse);
      expect(expirations, 0);
    });
  }

  test('인터넷이 끊겨도 기기에서는 로그아웃한다', () async {
    await auth.start(loginResult(isNew: false, agreed: true));
    server.offline = true;
    await auth.logout();
    expect(await auth.hasSession(), isFalse);
  });
}
