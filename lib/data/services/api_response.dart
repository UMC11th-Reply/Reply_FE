import 'package:dio/dio.dart';

typedef Json = Map<String, dynamic>;

extension JsonList on Json {
  /// 객체가 담긴 배열.
  List<Json> list(String key) => (this[key] as List).cast();
}

extension ApiData on Dio {
  /// 공통 응답에서 data만 꺼낸다.
  Future<Json> getData(String path, [Json? query]) async {
    final response = await get<Json>(path, queryParameters: query);
    return response.data!['data'] as Json;
  }
}

extension ApiError on DioException {
  /// 서버가 보낸 오류 코드. 주소가 잘못되어 공통 응답이 오지 않았으면 null이다.
  String? get code => switch (response?.data) {
    {'code': final String code} => code,
    _ => null,
  };
}

/// 서버 코드(REPLY_NOT_FOUND 형식)와 이름이 같은 값. 앱이 모르는 코드면 null이다.
T? fromCode<T extends Enum>(List<T> values, Object? code) {
  final name = (code as String?)?.replaceAll('_', '').toLowerCase();
  return values.where((value) => value.name.toLowerCase() == name).firstOrNull;
}

/// 이름이 같은 서버 코드. missingStore는 MISSING_STORE다.
String toCode(Enum value) => value.name
    .replaceAllMapped(RegExp('[A-Z]'), (match) => '_${match[0]}')
    .toUpperCase();
