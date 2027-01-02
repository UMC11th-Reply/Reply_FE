import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';

/// 요청을 기록하고 정해 둔 응답을 돌려주는 서버.
class FakeApi implements HttpClientAdapter {
  final requests = <RequestOptions>[];
  var _status = 200;
  Object? _body;

  /// 요청마다 다르게 답할 때 succeed나 fail을 부른다.
  void Function(RequestOptions request)? onRequest;

  RequestOptions get request => requests.last;

  /// 이 서버에 연결된 통신.
  late final dio = Dio(BaseOptions(baseUrl: 'https://test'))
    ..httpClientAdapter = this;

  void succeed(Object? data) {
    _status = 200;
    _body = {'success': true, 'code': 'OK', 'message': '성공', 'data': data};
  }

  void fail(int status, String code) {
    _status = status;
    _body = {'success': false, 'code': code, 'message': '실패', 'data': null};
  }

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    onRequest?.call(options);
    return ResponseBody.fromString(
      jsonEncode(_body),
      _status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}
