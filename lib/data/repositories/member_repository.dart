import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/api_client.dart';

/// 로그인한 회원의 정보를 서버에서 가져온다.
class MemberRepository {
  /// [_dio]는 로그인 토큰을 붙이는 통신이다.
  const MemberRepository(this._dio);

  final Dio _dio;

  /// 지금 로그인한 회원의 번호. 계정마다 바뀌지 않는다.
  Future<String> fetchMyId() async {
    final response = await _dio.get<Map<String, dynamic>>('/api/v1/members/me');
    final data = response.data!['data'] as Map<String, dynamic>;
    return '${data['id'] as int}';
  }
}

final memberRepositoryProvider = Provider<MemberRepository>(
  (ref) => MemberRepository(ref.watch(apiClientProvider)),
);
