import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../repositories/auth_repository.dart';

const _baseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'https://api-dev.repl.ai.kr',
);

Dio createDio() => Dio(
  BaseOptions(
    baseUrl: _baseUrl,
    connectTimeout: const Duration(seconds: 10),
    receiveTimeout: const Duration(seconds: 10),
  ),
);

/// 로그인이 필요한 API를 부를 때 쓴다. 토큰을 붙이고, 만료되면 새로 받아 한 번 더 보낸다.
final apiClientProvider = Provider<Dio>((ref) {
  final auth = ref.watch(authRepositoryProvider);
  final dio = createDio();
  dio.interceptors.add(AuthInterceptor(auth, dio));
  return dio;
});

class AuthInterceptor extends Interceptor {
  AuthInterceptor(this._auth, this._dio);

  final AuthRepository _auth;
  final Dio _dio;

  static const _token = 'accessToken';

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    try {
      final rejected = options.extra[_token] as String?;
      final token = await _auth.accessToken(rejected: rejected);
      options.headers['Authorization'] = 'Bearer $token';
      options.extra[_token] = token;
      options.extra['retried'] = rejected != null;
      handler.next(options);
    } catch (error) {
      handler.reject(DioException(requestOptions: options, error: error));
    }
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final options = err.requestOptions;
    if (err.response?.statusCode != 401 || options.extra['retried'] == true) {
      return handler.next(err);
    }
    try {
      handler.resolve(await _dio.fetch<dynamic>(options));
    } on DioException catch (error) {
      handler.next(error);
    }
  }
}
