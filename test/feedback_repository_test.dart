import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:reply/data/repositories/api_feedback_repository.dart';
import 'package:reply/data/services/feedback_image_picker.dart';
import 'package:reply/domain/models/feedback.dart';

import 'fake_api.dart';

const _path = '/api/v1/feedbacks';

Map<String, Object?> _item(
  int id,
  String type, {
  String status = 'RECEIVED',
  String? title,
  String? reason,
}) => {
  'id': id,
  'type': type,
  'status': status,
  'title': title,
  'reason': reason,
  'createdAt': '2027-01-01T00:05:00+09:00',
};

FeedbackDraft _bug(List<Uint8List> images) => FeedbackDraft(
  type: FeedbackType.bug,
  title: '제목',
  body: '내용',
  reproduction: Reproduction.unknown,
  images: images,
);

void main() {
  late FakeApi server;
  late FakeApi storage;
  late ApiFeedbackRepository repo;

  setUp(() {
    server = FakeApi()..dio.options.headers['Authorization'] = 'Bearer token';
    storage = FakeApi();
    repo = ApiFeedbackRepository(
      server.dio,
      storage.dio,
      () async => (version: '1.2.0', device: 'iPhone 16 · iOS 18.6'),
    );
  });

  /// 사진 주소는 부를 때마다 새로 주고, 접수에는 [rejection]이 있으면 그 오류로 답한다.
  void acceptPhotos({String? Function()? rejection}) {
    var count = 0;
    server.onRequest = (request) {
      final error = rejection?.call();
      if (request.path.endsWith('/presigned-url')) {
        count++;
        server.succeed({
          'imageKey': 'key-$count',
          'uploadUrl': 'https://storage/key-$count?X-Amz-Credential=a%2Fb',
        });
      } else if (error != null) {
        server.fail(400, error);
      } else {
        server.succeed(null);
      }
    };
  }

  List<Object?> submittedKeys() => [
    for (final request in server.requests)
      if (request.path == _path) (request.data as Map)['imageKeys'],
  ];

  test('문의를 끝까지 이어 받고 앱이 모르는 코드도 보여 준다', () async {
    server.onRequest = (request) => server.succeed(
      request.queryParameters['cursor'] == null
          ? {
              'items': [
                _item(3, 'BUG', status: 'APPLIED', title: '제목'),
                _item(2, 'AWKWARD', reason: 'MISSING_STORE'),
              ],
              'nextCursor': 'next+/=',
            }
          : {
              'items': [_item(1, 'NEW_TYPE', status: 'NEW', title: '옛 문의')],
              'nextCursor': null,
            },
    );
    final [bug, awkward, unknown] = await repo.list();
    expect(server.requests.map((request) => request.uri.queryParameters), [
      {'size': '100'},
      {'size': '100', 'cursor': 'next+/='},
    ]);
    expect((bug.id, bug.draft.summary), ('3', '제목'));
    expect(
      (bug.draft.type, bug.status),
      (FeedbackType.bug, FeedbackStatus.applied),
    );
    expect(bug.createdAt, DateTime.utc(2026, 12, 31, 15, 5));
    expect(awkward.draft.reason, FeedbackReason.missingStore);
    expect(awkward.draft.summary, '가게 정보가 빠졌어요');
    expect(
      (unknown.draft.type, unknown.status),
      (FeedbackType.inquiry, FeedbackStatus.received),
    );
  });

  test('상세에서 보낸 내용과 답변, 사진 주소를 읽는다', () async {
    server.succeed({
      ..._item(41, 'BUG', status: 'ANSWERED', title: '제목'),
      'content': '내용',
      'reproduction': 'UNKNOWN',
      'appVersion': '1.2.0',
      'device': 'iPhone 16 · iOS 18.6',
      'images': ['https://storage/1', 'https://storage/2'],
      'answer': {'content': '고쳤어요.', 'answeredAt': '2027-01-02T09:00:00+09:00'},
    });
    final entry = await repo.detail('41');
    expect(server.request.uri.path, '$_path/41');
    expect((entry.id, entry.draft.body), ('41', '내용'));
    expect(entry.draft.reproduction, Reproduction.unknown);
    expect(entry.environment, (
      version: '1.2.0',
      device: 'iPhone 16 · iOS 18.6',
    ));
    expect(entry.imageUrls, ['https://storage/1', 'https://storage/2']);
    expect(entry.answer, (text: '고쳤어요.', date: DateTime.utc(2027, 1, 2)));
  });

  test('버그 신고는 사진을 저장소에 올린 뒤 고른 순서로 접수한다', () async {
    final images = [Uint8List(3), Uint8List(5)];
    acceptPhotos();
    await repo.submit(_bug(images), requestId: 'request');
    final [first, second, submitted] = server.requests;
    expect(first.uri.path, '$_path/images/presigned-url');
    expect(first.data, {'contentType': 'image/png', 'sizeBytes': 3});
    expect(second.data, {'contentType': 'image/png', 'sizeBytes': 5});
    for (final (index, upload) in storage.requests.indexed) {
      expect(upload.method, 'PUT');
      expect(
        '${upload.uri}',
        'https://storage/key-${index + 1}?X-Amz-Credential=a%2Fb',
      );
      expect(upload.contentType, 'image/png');
      expect(upload.data, same(images[index]));
      // 로그인 토큰이 저장소에 가면 안 된다.
      expect(upload.headers, isNot(contains('Authorization')));
    }
    expect((submitted.method, submitted.uri.path), ('POST', _path));
    expect(submitted.headers['Idempotency-Key'], 'request');
    expect(submitted.data, {
      'type': 'BUG',
      'title': '제목',
      'content': '내용',
      'reproduction': 'UNKNOWN',
      'appVersion': '1.2.0',
      'device': 'iPhone 16 · iOS 18.6',
      'imageKeys': ['key-1', 'key-2'],
    });
  });

  test('버그 신고가 아니면 앱 버전과 기기를 보내지 않는다', () async {
    server.succeed(null);
    await repo.submit(
      const FeedbackDraft(
        type: FeedbackType.awkward,
        reason: FeedbackReason.missingStore,
      ),
      requestId: 'request',
    );
    expect(server.request.data, {
      'type': 'AWKWARD',
      'title': '',
      'content': '',
      'reason': 'MISSING_STORE',
      'imageKeys': <String>[],
    });
  });

  test('다시 보내면 못 올린 사진부터 이어 올리고, 새 요청이면 처음부터 올린다', () async {
    final draft = _bug([Uint8List(1), Uint8List(2)]);
    String? rejection = 'COMMON_INTERNAL_ERROR';
    acceptPhotos(rejection: () => rejection);
    Future<void> send([String id = 'request']) =>
        repo.submit(draft, requestId: id);
    storage.onRequest = (_) {
      if (storage.requests.length == 2) storage.fail(403, 'DENIED');
    };
    await expectLater(send(), throwsA(isA<DioException>()));
    expect(submittedKeys(), isEmpty);

    storage.onRequest = null;
    storage.succeed(null);
    await expectLater(send(), throwsA(isA<DioException>()));
    rejection = null;
    await send();
    expect(submittedKeys(), [
      ['key-1', 'key-3'],
      ['key-1', 'key-3'],
    ]);
    expect(storage.requests, hasLength(3));

    await send('other');
    expect(submittedKeys().last, ['key-4', 'key-5']);
  });

  test('올린 사진을 쓸 수 없다고 하면 다음에는 다시 올린다', () async {
    String? rejection = 'FEEDBACK_IMAGE_INVALID';
    acceptPhotos(rejection: () => rejection);
    Future<void> send() =>
        repo.submit(_bug([Uint8List(1)]), requestId: 'request');
    await expectLater(send(), throwsA(isA<DioException>()));
    rejection = null;
    await send();
    expect(submittedKeys(), [
      ['key-1'],
      ['key-2'],
    ]);
  });

  test('사진은 담긴 정보를 지워 PNG로 바꾸고 GIF는 받지 않는다', () async {
    // 설명(EXIF)에 SEOUL이 적힌 2x1 사진.
    final photo = base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAIAAAABCAIAAAB7QOjdAAAAIGVYSWZNTQAqAAAACAABAQ4AAg'
      'AAAAYAAAAaAAAAAFNFT1VMAK2ayvkAAAAPSURBVHjaY/zPwMDAwAAABggBAXI8yjIAAAAASUVO'
      'RK5CYII=',
    );
    expect(latin1.decode(photo), contains('SEOUL'));
    final png = await encodeFeedbackScreenshot(XFile.fromData(photo));
    expect(
      latin1.decode(png),
      allOf(contains('PNG'), isNot(contains('SEOUL'))),
    );
    await expectLater(
      encodeFeedbackScreenshot(XFile.fromData(photo, path: 'a.GIF')),
      throwsFormatException,
    );
  });
}
