import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:reply/data/repositories/api_notice_repository.dart';
import 'package:reply/data/repositories/api_store_repository.dart';
import 'package:reply/data/repositories/api_usage_repository.dart';
import 'package:reply/data/repositories/notice_repository.dart';
import 'package:reply/data/repositories/usage_repository.dart';
import 'package:reply/data/services/api_response.dart';
import 'package:reply/domain/models/reply_usage.dart';
import 'package:reply/domain/models/store_info.dart';
import 'package:reply/domain/models/store_notice.dart';

import 'fake_api.dart';

const _store = {
  'name': '리플리 카페',
  'category': 'CAFE',
  'reviewApps': ['NAVER_PLACE', 'COUPANG_EATS'],
  'menus': ['아메리카노', '크로플'],
  'contact': '000-0000-0000',
  'rewardPolicy': '다음 주문 때 챙겨 드려요',
  'bannedWords': <String>[],
  'noticeEnabled': true,
};

final _emptyStore = {
  ..._store,
  'name': null,
  'category': null,
  'reviewApps': <String>[],
  'menus': <String>[],
  'contact': null,
  'rewardPolicy': null,
};

const _cookie = {
  'id': 12,
  'content': '음료를 주문하시면 쿠키를 드려요.',
  'insertion': 'EVERY_REPLY',
  'pinned': false,
  'startDate': '2026-12-29',
  'endDate': '2026-12-31',
  'status': 'SCHEDULED',
};

const _pinned = {
  'id': 10,
  'content': '단체 주문은 전화로 말씀해 주세요.',
  'insertion': 'WHEN_RELATED',
  'pinned': true,
  'startDate': null,
  'endDate': null,
  'status': 'ONGOING',
};

Map<String, Object> _usage({String month = '2026-12', int adCount = 5}) => {
  'yearMonth': month,
  'baseCount': 30,
  'adCount': adCount,
  'usedCount': 4,
  'remainingCount': 26 + adCount,
  'nextResetDate': '2027-01-01',
  'dailyCounts': [
    {'date': '$month-02', 'count': 1},
    {'date': '$month-28', 'count': 2},
  ],
};

void main() {
  late FakeApi server;
  setUp(() => server = FakeApi());

  test('앱의 업종, 앱, 공지 넣는 방식은 서버 코드와 같다', () {
    List<String> codes(List<Enum> values) => [...values.map(toCode)];
    expect(codes(StoreCategory.values), [
      'RESTAURANT',
      'CAFE',
      'PUB',
      'HAIR',
      'BEAUTY',
      'FITNESS',
      'LODGING',
      'EDUCATION',
      'PET',
      'SHOPPING',
      'LIVING',
      'ETC',
    ]);
    expect(codes(ReviewApp.values), [
      'NAVER_PLACE',
      'KAKAO_MAP',
      'GOOGLE_MAPS',
      'BAEMIN',
      'COUPANG_EATS',
      'YOGIYO',
      'DDANGYO',
      'YANOLJA',
      'YEOGI',
      'SMART_STORE',
      'ETC',
    ]);
    expect(codes(NoticeInsertion.values), ['WHEN_RELATED', 'EVERY_REPLY']);
  });

  group('가게', () {
    late ApiStoreRepository repo;
    late FakeApi storage;
    setUp(() {
      storage = FakeApi();
      repo = ApiStoreRepository(server.dio, storage.dio);
    });

    test('프로필, 메뉴, 보상 정책을 읽고 모르는 앱은 뺀다', () async {
      server.succeed({
        ..._store,
        'reviewApps': ['NAVER_PLACE', 'NEW_APP', 'COUPANG_EATS'],
      });
      expect(
        await repo.fetchProfile(),
        const StoreProfile(
          name: '리플리 카페',
          category: StoreCategory.cafe,
          apps: {ReviewApp.naverPlace, ReviewApp.coupangEats},
        ),
      );
      expect(
        server.requests.map((request) => request.uri.path),
        unorderedEquals(['/api/v1/stores/me', '/api/v1/members/me']),
      );
      expect(await repo.fetchMenus(), ['아메리카노', '크로플']);
      expect(
        await repo.fetchRewardPolicy(),
        const RewardPolicy(policy: '다음 주문 때 챙겨 드려요', contact: '000-0000-0000'),
      );
    });

    test('온보딩에서 건너뛴 가게는 빈 값으로 읽는다', () async {
      server.succeed(_emptyStore);
      expect(await repo.fetchProfile(), const StoreProfile());
      expect(await repo.fetchMenus(), isEmpty);
      expect(await repo.fetchRewardPolicy(), const RewardPolicy());
    });

    test('화면마다 맡은 값만 보낸다', () async {
      server.succeed(_store);
      await repo.saveProfile(
        const StoreProfile(
          name: '리플리',
          category: StoreCategory.shopping,
          apps: {ReviewApp.smartStore},
        ),
      );
      expect(server.request.method, 'PATCH');
      expect(server.request.uri.path, '/api/v1/stores/me');
      expect(server.request.data, {
        'name': '리플리',
        'category': 'SHOPPING',
        'reviewApps': ['SMART_STORE'],
      });
      await repo.saveMenus(const []);
      expect(server.request.data, {'menus': <String>[]});
      await repo.saveRewardPolicy(const RewardPolicy(contact: '02-000-0000'));
      expect(server.request.data, {
        'rewardPolicy': '',
        'contact': '02-000-0000',
      });
    });

    void serveWithPhoto(String? url) =>
        server.succeed({..._store, 'profileImageUrl': url});

    test('고른 사진은 저장소에 바로 올린 뒤 프로필로 저장한다', () async {
      final bytes = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0]);
      server.succeed({
        'imageKey': 'profile/1/a.jpg',
        'uploadUrl': 'https://storage/profile/1/a.jpg?sign=1',
      });
      await repo.saveProfile(
        StoreProfile(
          name: '리플리',
          category: StoreCategory.cafe,
          photo: PickedStorePhoto(bytes),
        ),
      );
      final [_, issue, save] = server.requests;
      expect(issue.uri.path, '/api/v1/members/me/profile-image/upload-url');
      expect(issue.data, {'contentType': 'image/jpeg', 'sizeBytes': 4});
      expect(storage.request.method, 'PUT');
      expect('${storage.request.uri}', endsWith('a.jpg?sign=1'));
      expect(storage.request.data, bytes);
      expect(storage.request.contentType, 'image/jpeg');
      expect(save.method, 'PUT');
      expect(save.uri.path, '/api/v1/members/me/profile-image');
      expect(save.data, {'imageKey': 'profile/1/a.jpg'});
    });

    test('사진을 올리지 못하면 프로필 사진을 바꾸지 않고 실패를 알린다', () async {
      server.succeed({'imageKey': 'key', 'uploadUrl': 'https://storage/a'});
      storage.fail(403, 'DENIED');
      await expectLater(
        repo.saveProfile(
          StoreProfile(
            name: '리플리',
            category: StoreCategory.cafe,
            photo: PickedStorePhoto(Uint8List.fromList([0xFF, 0xD8, 0xFF])),
          ),
        ),
        throwsA(isA<DioException>()),
      );
      expect(server.requests, hasLength(2));
    });

    test('사진을 그대로 두면 다시 올리지 않고, 지웠을 때만 지운다', () async {
      serveWithPhoto('https://storage/a.jpg?sign=1');
      final profile = await repo.fetchProfile();
      await repo.saveProfile(profile);
      expect(server.request.method, 'PATCH');
      await repo.saveProfile(profile.copyWith(photo: () => null));
      expect(server.request.method, 'DELETE');
      expect(server.request.uri.path, '/api/v1/members/me/profile-image');
      await repo.saveProfile(profile.copyWith(photo: () => null));
      expect(server.request.method, 'PATCH', reason: '지울 사진이 없다');
      expect(storage.requests, isEmpty);
    });

    test('같은 사진이면 받은 주소를 그대로 쓰고, 바뀌면 새 주소를 쓴다', () async {
      Future<String?> photoUrl() async =>
          ((await repo.fetchProfile()).photo as SavedStorePhoto?)?.url;
      serveWithPhoto('https://storage/a.jpg?sign=1');
      expect(await photoUrl(), endsWith('a.jpg?sign=1'));
      serveWithPhoto('https://storage/a.jpg?sign=2');
      expect(await photoUrl(), endsWith('a.jpg?sign=1'));
      serveWithPhoto('https://storage/b.jpg?sign=3');
      expect(await photoUrl(), endsWith('b.jpg?sign=3'));
      serveWithPhoto(null);
      expect(await photoUrl(), isNull);
    });
  });

  group('공지', () {
    late ApiNoticeRepository repo;
    setUp(() => repo = ApiNoticeRepository(server.dio));

    test('목록을 읽는다', () async {
      server.succeed({
        'enabled': false,
        'updatedAt': '2026-12-26T10:00:00+09:00',
        'items': [
          _pinned,
          {..._cookie, 'insertion': 'NEW_WAY'},
        ],
      });
      final board = await repo.fetch();
      expect(server.request.uri.path, '/api/v1/stores/me/notices');
      expect(board.isEnabled, isFalse);
      expect(
        board.modifiedAt!.isAtSameMomentAs(DateTime.utc(2026, 12, 26, 1)),
        isTrue,
      );
      final [pinned, cookie] = board.notices;
      expect((pinned.id, pinned.isPinned), (10, true));
      expect((pinned.startDate, pinned.endDate), (null, null));
      expect(cookie.startDate, DateTime(2026, 12, 29));
      expect(cookie.endDate, DateTime(2026, 12, 31));
      expect(cookie.insertion, NoticeInsertion.whenRelated);

      server.succeed({'enabled': true, 'updatedAt': null, 'items': <Object>[]});
      expect((await repo.fetch()).modifiedAt, isNull);
    });

    test('추가하면 서버가 정한 번호를 돌려주고, 고정한 공지는 날짜를 보내지 않는다', () async {
      server.succeed(_cookie);
      final added = await repo.add(
        StoreNotice(
          id: StoreNotice.unsavedId,
          content: '음료를 주문하시면 쿠키를 드려요.',
          insertion: NoticeInsertion.everyReply,
          startDate: DateTime(2026, 12, 29),
          endDate: DateTime(2026, 12, 31),
        ),
      );
      expect(added.id, 12);
      expect(server.request.method, 'POST');
      expect(server.request.data, {
        'content': '음료를 주문하시면 쿠키를 드려요.',
        'insertion': 'EVERY_REPLY',
        'pinned': false,
        'startDate': '2026-12-29',
        'endDate': '2026-12-31',
      });

      server.succeed(_pinned);
      await repo.update(
        const StoreNotice(id: 10, content: '고정', isPinned: true),
      );
      expect(server.request.method, 'PATCH');
      expect(server.request.uri.path, '/api/v1/stores/me/notices/10');
      expect(server.request.data, {
        'content': '고정',
        'insertion': 'WHEN_RELATED',
        'pinned': true,
      });
    });

    test('순서와 스위치를 저장하고 지운다', () async {
      server.succeed(null);
      await repo.reorder([12, 10]);
      expect(server.request.method, 'PUT');
      expect(server.request.uri.path, '/api/v1/stores/me/notices/order');
      expect(server.request.data, {
        'noticeIds': [12, 10],
      });
      await repo.setEnabled(false);
      expect(server.request.method, 'PATCH');
      expect(server.request.uri.path, '/api/v1/stores/me');
      expect(server.request.data, {'noticeEnabled': false});
      await repo.remove(12);
      expect(server.request.method, 'DELETE');
      expect(server.request.uri.path, '/api/v1/stores/me/notices/12');
    });

    test('이미 지운 공지는 지운 것으로 보고, 다른 오류는 알린다', () async {
      server.fail(404, 'NOTICE_NOT_FOUND');
      await repo.remove(12);
      server.fail(404, 'COMMON_NOT_FOUND');
      await expectLater(repo.remove(12), throwsA(isA<NoticeBoardOutdated>()));
    });

    test('서버의 공지와 달라 거절되면 연결 실패와 구분한다', () async {
      const notice = StoreNotice(id: 10, content: '고정', isPinned: true);
      for (final (status, code) in [
        (409, 'NOTICE_LIMIT_EXCEEDED'),
        (409, 'NOTICE_PIN_LIMIT_EXCEEDED'),
        (409, 'NOTICE_EVERY_REPLY_EXISTS'),
        (404, 'NOTICE_NOT_FOUND'),
        (400, 'COMMON_INVALID_INPUT'),
      ]) {
        server.fail(status, code);
        for (final request in [
          repo.add(notice),
          repo.update(notice),
          repo.reorder([10]),
          repo.setEnabled(true),
        ]) {
          await expectLater(request, throwsA(isA<NoticeBoardOutdated>()));
        }
      }
      server.fail(500, 'COMMON_INTERNAL_ERROR');
      await expectLater(repo.add(notice), throwsA(isA<DioException>()));
    });
  });

  group('사용량', () {
    var now = DateTime(2026, 12, 28, 9);
    late ApiUsageRepository repo;
    setUp(() {
      now = DateTime(2026, 12, 28, 9);
      repo = ApiUsageRepository(
        server.dio,
        () => now,
        rewardDelays: const [Duration.zero, Duration.zero],
      );
    });

    test('사용한 횟수는 날짜별 합이 아니라 서버의 값을 쓴다', () async {
      server.succeed(_usage());
      final usage = await repo.fetch();
      expect(server.request.uri.path, '/api/v1/usages/me');
      expect(usage.today, now);
      expect(usage.dailyCounts, {2: 1, 28: 2});
      expect((usage.baseCount, usage.adCount), (30, 5));
      expect((usage.usedCount, usage.remainingCount), (4, 31));
    });

    test('기기의 달이 서버와 다르면 서버의 달을 보여 준다', () async {
      server.succeed(_usage());
      now = DateTime(2027, 1, 1);
      expect((await repo.fetch()).today, DateTime(2026, 12, 31));
      now = DateTime(2026, 11, 30, 23, 59);
      expect((await repo.fetch()).today, DateTime(2026, 12));
    });

    test('광고로 받은 횟수가 늘 때까지 확인하고, 늘지 않으면 실패한다', () async {
      final before = ReplyUsage(today: now, adCount: 5);
      server.succeed(_usage());
      await expectLater(
        repo.receiveAdReward(before),
        throwsA(isA<AdRewardNotReceived>()),
      );
      expect(server.requests, hasLength(2));
      server.succeed(_usage(adCount: 10));
      expect((await repo.receiveAdReward(before)).adCount, 10);
      expect(server.requests, hasLength(3));
    });

    test('광고를 보는 사이에 달이 바뀌어도 받은 것을 안다', () async {
      final before = ReplyUsage(today: now, adCount: 10);
      now = DateTime(2027, 1, 1, 0, 1);
      server.succeed(_usage(month: '2027-01'));
      expect((await repo.receiveAdReward(before)).adCount, 5);
    });
  });
}
