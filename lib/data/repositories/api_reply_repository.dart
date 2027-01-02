import 'package:dio/dio.dart';

import '../../domain/models/reply_record.dart';
import '../services/api_response.dart';
import 'reply_repository.dart';

class ApiReplyRepository implements ReplyRepository {
  /// [_dio]는 로그인 토큰을 붙이는 통신이다.
  const ApiReplyRepository(this._dio);

  static const _path = '/api/v1/replies';

  final Dio _dio;

  @override
  Future<ReplyPage> fetchReplies({
    ReplyQuery query = const ReplyQuery(),
    int size = 20,
    String? cursor,
  }) async {
    final data = await _dio.getData(_path, {
      if (query.keyword.isNotEmpty) 'keyword': query.keyword,
      if (query.filters.isNotEmpty)
        'filters': [
          for (final filter in query.filters)
            if (filter.situations.isEmpty)
              filter.name.toUpperCase()
            else
              for (final situation in filter.situations)
                situation.name.toUpperCase(),
        ],
      'cause': ?query.cause?.name.toUpperCase(),
      ..._dates(query.period),
      'size': size,
      'cursor': ?cursor,
    });
    return ReplyPage(
      items: [for (final item in data.list('items')) _record(item)],
      totalCount: data['totalCount'] as int,
      nextCursor: data['nextCursor'] as String?,
      causeCounts: {
        for (final item in data.list('causeCounts'))
          ?fromCode(ReviewCause.values, item['cause']): item['count'] as int,
      },
    );
  }

  @override
  Future<ReplyRecord> fetchReply(String id) async =>
      _record(await _found(_dio.getData('$_path/$id')));

  @override
  Future<void> deleteReply(String id) =>
      _found(_dio.delete<void>('$_path/$id'));

  @override
  Future<void> deleteAllReplies({ReplyPeriod? period}) =>
      _dio.delete<void>(_path, queryParameters: _dates(period));

  static Future<T> _found<T>(Future<T> request) async {
    try {
      return await request;
    } on DioException catch (error) {
      if (error.code == 'REPLY_NOT_FOUND') throw const ReplyNotFound();
      rethrow;
    }
  }

  static ReplyRecord _record(Json json) => ReplyRecord(
    id: '${json['id']}',
    review: json['review'] as String?,
    reply: json['content'] as String,
    createdAt: DateTime.parse(json['createdAt'] as String),
    situation: fromCode(ReviewSituation.values, json['situation']),
    causes: [
      for (final cause in json['causes'] as List)
        ?fromCode(ReviewCause.values, cause),
    ],
    urgent: json['urgent'] as bool,
    rating: json['rating'] as int?,
  );

  static Map<String, String> _dates(ReplyPeriod? period) => {
    if (period != null) ...{
      'startDate': _date(period.start),
      'endDate': _date(period.end),
    },
  };

  static String _date(DateTime date) => date.toIso8601String().substring(0, 10);
}
