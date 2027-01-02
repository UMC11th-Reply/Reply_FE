import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../../domain/models/feedback.dart';
import '../services/api_response.dart';
import 'feedback_repository.dart';

class ApiFeedbackRepository implements FeedbackRepository {
  /// [_dio]는 로그인 토큰을 붙이는 통신이다.
  /// [_storage]는 사진을 저장소에 바로 올리는 통신이라 토큰을 붙이지 않는다.
  ApiFeedbackRepository(this._dio, this._storage, this._environment);

  static const _path = '/api/v1/feedbacks';

  final Dio _dio;
  final Dio _storage;
  final Future<({String version, String device})> Function() _environment;

  /// 요청마다 이미 올린 사진의 키. 다시 보낼 때 키가 달라지면 서버가 다른 내용으로 본다.
  final _uploaded = <String, List<String>>{};

  @override
  Future<List<FeedbackEntry>> list() async {
    final entries = <FeedbackEntry>[];
    String? cursor;
    do {
      final data = await _dio.getData(_path, {'size': 100, 'cursor': ?cursor});
      entries.addAll(data.list('items').map(_entry));
      cursor = data['nextCursor'] as String?;
    } while (cursor != null);
    return entries;
  }

  @override
  Future<FeedbackEntry> detail(String id) async =>
      _entry(await _dio.getData('$_path/$id'));

  @override
  Future<void> submit(FeedbackDraft draft, {required String requestId}) async {
    final environment = draft.type == FeedbackType.bug
        ? await _environment()
        : null;
    final imageKeys = _uploaded[requestId] ??= [];
    for (final image in draft.images.skip(imageKeys.length).toList()) {
      imageKeys.add(await _upload(image));
    }
    try {
      await _dio.post<void>(
        _path,
        data: {
          'type': toCode(draft.type),
          'title': draft.title,
          'content': draft.body,
          if (draft.reason case final reason?) 'reason': toCode(reason),
          if (draft.reproduction case final reproduction?)
            'reproduction': toCode(reproduction),
          'appVersion': ?environment?.version,
          'device': ?environment?.device,
          'imageKeys': imageKeys,
        },
        options: Options(headers: {'Idempotency-Key': requestId}),
      );
      _uploaded.remove(requestId);
    } on DioException catch (error) {
      // 올린 사진을 쓸 수 없으면 다음에 보낼 때 다시 올린다.
      if (error.code == 'FEEDBACK_IMAGE_INVALID') _uploaded.remove(requestId);
      rethrow;
    }
  }

  /// 올린 사진을 가리키는 키를 준다.
  Future<String> _upload(Uint8List png) async {
    const contentType = 'image/png';
    final response = await _dio.post<Json>(
      '$_path/images/presigned-url',
      data: {'contentType': contentType, 'sizeBytes': png.length},
    );
    final target = response.data!['data'] as Json;
    // 발급받을 때 보낸 형식과 크기가 다르면 저장소가 거절한다.
    await _storage.put<void>(
      target['uploadUrl'] as String,
      data: png,
      options: Options(contentType: contentType),
    );
    return target['imageKey'] as String;
  }

  static FeedbackEntry _entry(Json json) {
    final answer = json['answer'] as Json?;
    return FeedbackEntry(
      id: '${json['id']}',
      createdAt: DateTime.parse(json['createdAt'] as String),
      // 앱이 모르는 코드여도 목록은 볼 수 있게 한다.
      status:
          fromCode(FeedbackStatus.values, json['status']) ??
          FeedbackStatus.received,
      draft: FeedbackDraft(
        type:
            fromCode(FeedbackType.values, json['type']) ?? FeedbackType.inquiry,
        title: json['title'] as String? ?? '',
        body: json['content'] as String? ?? '',
        reason: fromCode(FeedbackReason.values, json['reason']),
        reproduction: fromCode(Reproduction.values, json['reproduction']),
      ),
      answer: answer == null
          ? null
          : (
              text: answer['content'] as String,
              date: DateTime.parse(answer['answeredAt'] as String),
            ),
      environment: switch (json) {
        {'appVersion': final String version, 'device': final String device} => (
          version: version,
          device: device,
        ),
        _ => null,
      },
      imageUrls: [...?(json['images'] as List?)?.cast<String>()],
    );
  }
}
