import 'package:dio/dio.dart';

import '../../domain/models/store_notice.dart';
import '../services/api_response.dart';
import 'notice_repository.dart';

class ApiNoticeRepository implements NoticeRepository {
  /// [_dio]는 로그인 토큰을 붙이는 통신이다.
  const ApiNoticeRepository(this._dio);

  static const _storePath = '/api/v1/stores/me';
  static const _path = '$_storePath/notices';

  final Dio _dio;

  @override
  Future<NoticeBoard> fetch() async {
    final data = await _dio.getData(_path);
    return NoticeBoard(
      isEnabled: data['enabled'] as bool,
      modifiedAt: switch (data['updatedAt']) {
        final String at => DateTime.parse(at).toLocal(),
        _ => null,
      },
      notices: [for (final item in data.list('items')) _notice(item)],
    );
  }

  @override
  Future<void> setEnabled(bool isEnabled) => _checked(
    _dio.patch<void>(_storePath, data: {'noticeEnabled': isEnabled}),
  );

  @override
  Future<StoreNotice> add(StoreNotice notice) async {
    final response = await _checked(
      _dio.post<Json>(_path, data: _body(notice)),
    );
    return _notice(response.data!['data'] as Json);
  }

  @override
  Future<void> update(StoreNotice notice) =>
      _checked(_dio.patch<void>('$_path/${notice.id}', data: _body(notice)));

  @override
  Future<void> remove(int id) async {
    await _checked(() async {
      try {
        await _dio.delete<void>('$_path/$id');
      } on DioException catch (error) {
        // 다른 기기에서 이미 지운 공지면 더 할 일이 없어 성공으로 본다.
        if (error.code != 'NOTICE_NOT_FOUND') rethrow;
      }
    }());
  }

  @override
  Future<void> reorder(List<int> ids) =>
      _checked(_dio.put<void>('$_path/order', data: {'noticeIds': ids}));

  static Future<T> _checked<T>(Future<T> request) async {
    try {
      return await request;
    } on DioException catch (error) {
      // 응답을 늦게 받았을 때는 서버에 이미 저장됐을 수 있다.
      if (error.type == DioExceptionType.receiveTimeout ||
          const {400, 404, 409}.contains(error.response?.statusCode)) {
        throw const NoticeBoardOutdated();
      }
      rethrow;
    }
  }

  static Json _body(StoreNotice notice) => {
    'content': notice.content,
    'insertion': toCode(notice.insertion),
    'pinned': notice.isPinned,
    if (!notice.isPinned) ...{
      'startDate': _date(notice.startDate!),
      'endDate': _date(notice.endDate!),
    },
  };

  static StoreNotice _notice(Json json) => StoreNotice(
    id: json['id'] as int,
    content: json['content'] as String,
    insertion:
        fromCode(NoticeInsertion.values, json['insertion']) ??
        NoticeInsertion.whenRelated,
    isPinned: json['pinned'] as bool,
    startDate: _parseDate(json['startDate']),
    endDate: _parseDate(json['endDate']),
  );

  // 날짜만 있는 값이라 시간대를 바꾸지 않는다.
  static String _date(DateTime date) => date.toIso8601String().substring(0, 10);

  static DateTime? _parseDate(Object? date) =>
      date == null ? null : DateTime.parse(date as String);
}
