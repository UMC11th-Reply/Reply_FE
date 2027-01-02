import 'package:flutter/material.dart';
import 'package:flutter_riverpod/misc.dart';
import 'package:reply/data/clock.dart';
import 'package:reply/data/repositories/notice_repository.dart';
import 'package:reply/data/repositories/store_repository.dart';
import 'package:reply/data/repositories/usage_repository.dart';
import 'package:reply/domain/models/reply_usage.dart';
import 'package:reply/domain/models/store_info.dart';
import 'package:reply/domain/models/store_notice.dart';

/// 가게, 공지, 사용량을 서버 대신 목데이터로 보여 준다.
List<Override> mockStoreData() => [
  storeRepositoryProvider.overrideWithValue(MockStoreRepository()),
  noticeRepositoryProvider.overrideWith(
    (ref) => MockNoticeRepository(ref.read(clockProvider)()),
  ),
  usageRepositoryProvider.overrideWith(
    (ref) => MockUsageRepository(ref.read(clockProvider)),
  ),
];

class MockNoticeRepository implements NoticeRepository {
  MockNoticeRepository(this._now) : _board = _sample(_now);

  final DateTime _now;
  NoticeBoard _board;

  // 언제 실행해도 지난 공지가 되지 않게 오늘을 기준으로 날짜를 만든다.
  static NoticeBoard _sample(DateTime now) {
    final monthEnd = DateTime(now.year, now.month + 1, 0);
    final dayOff = DateTime(now.year, now.month + 1, 2);
    final lastMonth = DateTime(now.year, now.month - 1);
    return NoticeBoard(
      modifiedAt: DateTime(now.year, now.month, now.day - 2),
      notices: [
        const StoreNotice(
          id: 2,
          content: '단체 주문은 하루 전에 전화로 말씀해 주세요.',
          isPinned: true,
        ),
        StoreNotice(
          id: 3,
          content: '${now.month}월 한 달간 음료 주문 시 쿠키를 드려요.',
          startDate: DateTime(now.year, now.month),
          endDate: monthEnd,
        ),
        StoreNotice(
          id: 4,
          content: '${dayOff.month}월 2일은 가게 정비로 하루 쉬어요.',
          startDate: DateTime(now.year, now.month, now.day),
          endDate: dayOff,
        ),
        StoreNotice(
          id: 1,
          content: '${lastMonth.month}월에는 텀블러를 가져오시면 할인해 드려요.',
          startDate: lastMonth,
          endDate: DateTime(now.year, now.month, 0),
        ),
      ],
    );
  }

  @override
  Future<NoticeBoard> fetch() async => _board;

  /// 목록을 통째로 바꾼다. 아래의 바꾸는 함수는 모두 이 함수로 저장한다.
  Future<void> save(NoticeBoard board) async => _board = board;

  Future<void> _saveNotices(List<StoreNotice> notices) =>
      save(_board.copyWith(notices: notices, modifiedAt: _now));

  @override
  Future<void> setEnabled(bool isEnabled) =>
      save(_board.copyWith(isEnabled: isEnabled));

  @override
  Future<StoreNotice> add(StoreNotice notice) async {
    final lastId = _board.newestFirst.firstOrNull?.id ?? 0;
    final added = notice.withId(lastId + 1);
    await _saveNotices([..._board.notices, added]);
    return added;
  }

  @override
  Future<void> update(StoreNotice notice) => _saveNotices([
    for (final item in _board.notices) item.id == notice.id ? notice : item,
  ]);

  @override
  Future<void> remove(int id) => _saveNotices([
    for (final item in _board.notices)
      if (item.id != id) item,
  ]);

  @override
  Future<void> reorder(List<int> ids) => _saveNotices([
    for (final id in ids) _board.notices.singleWhere((item) => item.id == id),
  ]);
}

class MockStoreRepository implements StoreRepository {
  StoreProfile _profile = const StoreProfile(
    name: '리플리 카페',
    category: StoreCategory.cafe,
    apps: {ReviewApp.baemin, ReviewApp.coupangEats},
  );
  List<String> _menus = const ['아메리카노', '카페 라떼', '딸기 라떼', '크로플', '바스크 치즈케이크'];
  RewardPolicy _rewardPolicy = const RewardPolicy(
    policy: '누락되면 다음 주문 때 서비스로 챙겨 드려요',
  );

  @override
  Future<StoreProfile> fetchProfile() async => _profile;

  @override
  Future<void> saveProfile(StoreProfile profile) async => _profile = profile;

  @override
  Future<List<String>> fetchMenus() async => _menus;

  @override
  Future<void> saveMenus(List<String> menus) async =>
      _menus = List.unmodifiable(menus);

  @override
  Future<RewardPolicy> fetchRewardPolicy() async => _rewardPolicy;

  @override
  Future<void> saveRewardPolicy(RewardPolicy policy) async =>
      _rewardPolicy = policy;
}

class MockUsageRepository implements UsageRepository {
  MockUsageRepository(this._clock) : _usage = _sample(_clock());

  final DateTime Function() _clock;
  ReplyUsage _usage;

  static const _sampleCounts = {
    2: 1,
    4: 2,
    7: 3,
    9: 1,
    12: 1,
    15: 2,
    18: 1,
    21: 2,
    22: 1,
  };

  // 오늘보다 뒤의 날짜에는 사용 기록이 생기지 않게 한다.
  static ReplyUsage _sample(DateTime today) {
    final dailyCounts = {
      for (final MapEntry(key: day, value: count) in _sampleCounts.entries)
        if (day <= today.day) day: count,
    };
    return ReplyUsage(
      today: today,
      adCount: adRewardCount,
      usedCount: dailyCounts.values.fold(0, (sum, count) => sum + count),
      dailyCounts: dailyCounts,
    );
  }

  // 달이 바뀌면 사용 기록과 광고로 받은 답글을 비우고 새로 시작한다.
  ReplyUsage _current() {
    final today = _clock();
    final isSameMonth = DateUtils.isSameMonth(today, _usage.today);
    return _usage = isSameMonth
        ? _usage.copyWith(today: today)
        : ReplyUsage(today: today);
  }

  @override
  Future<ReplyUsage> fetch() async => _current();

  @override
  Future<ReplyUsage> receiveAdReward(ReplyUsage before) async {
    final usage = _current();
    return _usage = usage.copyWith(adCount: usage.adCount + adRewardCount);
  }
}
