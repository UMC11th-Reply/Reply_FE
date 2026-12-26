import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/models/store_info.dart';

abstract interface class StoreRepository {
  Future<StoreProfile> fetchProfile();
  Future<void> saveProfile(StoreProfile profile);
  Future<List<String>> fetchMenus();
  Future<void> saveMenus(List<String> menus);
  Future<RewardPolicy> fetchRewardPolicy();
  Future<void> saveRewardPolicy(RewardPolicy policy);
}

/// 서버 연동 전까지 쓰는 목데이터. 앱을 실행하는 동안에만 값을 기억한다.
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

final storeRepositoryProvider = Provider<StoreRepository>(
  (ref) => MockStoreRepository(),
);
