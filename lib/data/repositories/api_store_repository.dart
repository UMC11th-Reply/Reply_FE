import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../../domain/models/store_info.dart';
import '../services/api_response.dart';
import '../services/profile_photo_picker.dart';
import 'store_repository.dart';

class ApiStoreRepository implements StoreRepository {
  /// [_dio]는 로그인 토큰을 붙이는 통신이다.
  /// [_storage]는 사진을 저장소에 바로 올리는 통신이라 토큰을 붙이지 않는다.
  ApiStoreRepository(this._dio, this._storage);

  static const _path = '/api/v1/stores/me';
  static const _memberPath = '/api/v1/members/me';
  static const _photoPath = '$_memberPath/profile-image';

  final Dio _dio;
  final Dio _storage;

  /// 마지막으로 불러온 사진.
  SavedStorePhoto? _photo;
  DateTime _photoFetchedAt = DateTime(0);

  /// 온보딩에서 가게 정보를 건너뛰었으면 이름과 업종이 비어 있다.
  @override
  Future<StoreProfile> fetchProfile() async {
    final (data, member) = await (
      _dio.getData(_path),
      _dio.getData(_memberPath),
    ).wait;
    return StoreProfile(
      name: data['name'] as String? ?? '',
      category: fromCode(StoreCategory.values, data['category']),
      apps: {
        for (final app in data['reviewApps'] as List)
          ?fromCode(ReviewApp.values, app),
      },
      photo: _savedPhoto(member['profileImageUrl'] as String?),
    );
  }

  /// 사진 주소는 부를 때마다 바뀌고 1시간 뒤에 끝난다. 같은 사진이면 쓰던 주소를 그대로 써서
  /// 앱으로 돌아올 때마다 다시 내려받지 않게 한다.
  SavedStorePhoto? _savedPhoto(String? url) {
    if (url == null) return _photo = null;
    final now = DateTime.now();
    if (_photo case final photo?
        when Uri.parse(photo.url).path == Uri.parse(url).path &&
            now.difference(_photoFetchedAt) < const Duration(minutes: 50)) {
      return photo;
    }
    _photoFetchedAt = now;
    return _photo = SavedStorePhoto(url);
  }

  /// 이름, 업종, 앱은 서로 맞아야 저장되므로 함께 보낸다.
  @override
  Future<void> saveProfile(StoreProfile profile) async {
    await _save({
      'name': profile.name,
      'category': toCode(profile.category!),
      'reviewApps': [for (final app in profile.apps) toCode(app)],
    });
    switch (profile.photo) {
      case PickedStorePhoto(:final bytes):
        await _uploadPhoto(bytes);
      case null when _photo != null:
        await _dio.delete<void>(_photoPath);
        _photo = null;
      case SavedStorePhoto() || null:
    }
  }

  Future<void> _uploadPhoto(Uint8List bytes) async {
    final contentType = photoContentType(bytes);
    final response = await _dio.post<Json>(
      '$_photoPath/upload-url',
      data: {'contentType': contentType, 'sizeBytes': bytes.length},
    );
    final target = response.data!['data'] as Json;
    // 주소를 받을 때 보낸 형식과 크기가 다르면 저장소가 거절한다.
    await _storage.put<void>(
      target['uploadUrl'] as String,
      data: bytes,
      options: Options(contentType: contentType),
    );
    await _dio.put<void>(_photoPath, data: {'imageKey': target['imageKey']});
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
