import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../../domain/models/store_info.dart';
import '../services/api_response.dart';
import 'store_repository.dart';

class ApiStoreRepository implements StoreRepository {
  /// [_dio]는 로그인 토큰을 붙이는 통신이다.
  ApiStoreRepository(this._dio);

  static const _path = '/api/v1/stores/me';

  final Dio _dio;

  /// ponytail: 사진 API가 생기기 전까지 앱을 켜 둔 동안에만 기억한다.
  Uint8List? _photo;

  /// 온보딩에서 가게 정보를 건너뛰었으면 이름과 업종이 비어 있다.
  @override
  Future<StoreProfile> fetchProfile() async {
    final data = await _dio.getData(_path);
    return StoreProfile(
      name: data['name'] as String? ?? '',
      category: fromCode(StoreCategory.values, data['category']),
      apps: {
        for (final app in data['reviewApps'] as List)
          ?fromCode(ReviewApp.values, app),
      },
      photo: _photo,
    );
  }

  /// 이름, 업종, 앱은 서로 맞아야 저장되므로 함께 보낸다.
  @override
  Future<void> saveProfile(StoreProfile profile) async {
    await _save({
      'name': profile.name,
      'category': toCode(profile.category!),
      'reviewApps': [for (final app in profile.apps) toCode(app)],
    });
    _photo = profile.photo;
  }

  @override
  Future<List<String>> fetchMenus() async =>
      ((await _dio.getData(_path))['menus'] as List).cast();

  @override
  Future<void> saveMenus(List<String> menus) => _save({'menus': menus});

  @override
  Future<RewardPolicy> fetchRewardPolicy() async {
    final data = await _dio.getData(_path);
    return RewardPolicy(
      policy: data['rewardPolicy'] as String? ?? '',
      contact: data['contact'] as String? ?? '',
    );
  }

  /// 빈 글을 보내면 저장된 값을 지운다.
  @override
  Future<void> saveRewardPolicy(RewardPolicy policy) =>
      _save({'rewardPolicy': policy.policy, 'contact': policy.contact});

  Future<void> _save(Json changes) => _dio.patch<void>(_path, data: changes);
}
