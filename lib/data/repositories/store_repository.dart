import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/models/store_info.dart';
import '../services/api_client.dart';
import 'api_store_repository.dart';

abstract interface class StoreRepository {
  Future<StoreProfile> fetchProfile();
  Future<void> saveProfile(StoreProfile profile);
  Future<List<String>> fetchMenus();
  Future<void> saveMenus(List<String> menus);
  Future<RewardPolicy> fetchRewardPolicy();
  Future<void> saveRewardPolicy(RewardPolicy policy);
}

// 로그아웃하면 기억하던 사진 주소도 비우도록 쓰는 화면이 없을 때 지운다.
final storeRepositoryProvider = Provider.autoDispose<StoreRepository>(
  (ref) => ApiStoreRepository(ref.watch(apiClientProvider), createDio()),
);
