import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reply/data/repositories/auth_repository.dart';
import 'package:reply/data/repositories/member_repository.dart';
import 'package:reply/data/services/api_client.dart';

import 'auth_support.dart';

class _Server implements HttpClientAdapter {
  Object? data = const {'id': 12, 'provider': 'KAKAO'};
  String accepted = 'Bearer a1';
  final requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final authorized = options.headers['Authorization'] == accepted;
    return ResponseBody.fromString(
      jsonEncode({'data': authorized ? data : null}),
      authorized ? 200 : 401,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

class _Auth extends FakeAuthRepository {
  @override
  Future<String> accessToken({String? rejected}) async =>
      rejected == null ? 'a1' : 'a2';
}

void main() {
  late _Server server;
  late MemberRepository members;

  setUp(() {
    server = _Server();
    final dio = Dio(BaseOptions(baseUrl: 'https://test'))
      ..httpClientAdapter = server;
    dio.interceptors.add(AuthInterceptor(_Auth(), dio));
    members = MemberRepository(dio);
  });

  test('내 정보 조회의 회원 번호를 문자열로 준다', () async {
    expect(await members.fetchMyId(), '12');
    expect(server.requests.single.method, 'GET');
    expect(server.requests.single.path, '/api/v1/members/me');
  });

  test('토큰이 만료됐으면 새 토큰으로 다시 묻는다', () async {
    server.accepted = 'Bearer a2';
    expect(await members.fetchMyId(), '12');
    expect(server.requests, hasLength(2));
  });

  test('새 토큰까지 거절되면 로그인이 끝난 것으로 알린다', () async {
    server.accepted = 'Bearer a3';
    await expectLater(members.fetchMyId(), throwsA(isA<SignedOutException>()));
    expect(server.requests, hasLength(2));
  });

  for (final data in [null, const <String, Object>{}]) {
    test('회원 번호가 없으면 오류로 끝난다 ($data)', () async {
      server.data = data;
      await expectLater(members.fetchMyId(), throwsA(isA<TypeError>()));
    });
  }
}
