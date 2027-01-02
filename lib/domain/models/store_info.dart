import 'package:flutter/foundation.dart';

const storeNameMaxLength = 20;
const rewardPolicyMaxLength = 50;
const storeContactMaxLength = 14;
const storeMenuMaxCount = 50;

/// 화면에 보여 주는 순서대로 적는다.
enum ReviewApp {
  naverPlace('네이버 플레이스'),
  kakaoMap('카카오맵'),
  googleMaps('구글 지도'),
  baemin('배민'),
  coupangEats('쿠팡이츠'),
  yogiyo('요기요'),
  ddangyo('땡겨요'),
  yanolja('야놀자(NOL)'),
  yeogi('여기어때'),
  smartStore('스마트스토어'),
  etc('기타');

  const ReviewApp(this.label);
  final String label;
}

const _deliveryApps = {
  ReviewApp.baemin,
  ReviewApp.coupangEats,
  ReviewApp.yogiyo,
  ReviewApp.ddangyo,
};

enum StoreCategory {
  restaurant('음식점', _deliveryApps),
  cafe('카페, 디저트', _deliveryApps),
  pub('주점', _deliveryApps),
  hair('헤어'),
  beauty('네일, 뷰티'),
  fitness('운동'),
  lodging('숙박', {ReviewApp.yanolja, ReviewApp.yeogi}),
  education('학원, 교육'),
  pet('반려동물'),
  shopping('쇼핑, 판매', {ReviewApp.smartStore}),
  living('생활서비스'),
  etc('기타');

  const StoreCategory(this.label, [this._ownApps = const {}]);
  final String label;
  final Set<ReviewApp> _ownApps;

  /// 이 업종에서 고를 수 있는 앱. 지도 앱과 기타는 모든 업종에 있다.
  List<ReviewApp> get reviewApps => [
    for (final app in ReviewApp.values)
      if (this == etc || _commonApps.contains(app) || _ownApps.contains(app))
        app,
  ];
}

const _commonApps = {
  ReviewApp.naverPlace,
  ReviewApp.kakaoMap,
  ReviewApp.googleMaps,
  ReviewApp.etc,
};

/// 직접 올린 가게 사진.
sealed class StorePhoto {
  const StorePhoto();
}

/// 서버에 저장된 사진. 주소는 잠시 동안만 쓸 수 있다.
class SavedStorePhoto extends StorePhoto {
  const SavedStorePhoto(this.url);

  final String url;
}

/// 기기에서 골랐고 아직 저장하지 않은 사진.
class PickedStorePhoto extends StorePhoto {
  const PickedStorePhoto(this.bytes);

  final Uint8List bytes;
}

@immutable
class StoreProfile {
  const StoreProfile({
    this.name = '',
    this.category,
    this.apps = const {},
    this.photo,
  });

  final String name;
  final StoreCategory? category;
  final Set<ReviewApp> apps;

  /// 직접 올린 사진. 없으면 업종 아이콘을 보여 준다.
  final StorePhoto? photo;

  StoreProfile copyWith({
    String? name,
    StoreCategory? category,
    Set<ReviewApp>? apps,
    StorePhoto? Function()? photo,
  }) => StoreProfile(
    name: name ?? this.name,
    category: category ?? this.category,
    apps: apps ?? this.apps,
    photo: photo == null ? this.photo : photo(),
  );

  @override
  bool operator ==(Object other) =>
      other is StoreProfile &&
      other.name == name &&
      other.category == category &&
      setEquals(other.apps, apps) &&
      identical(other.photo, photo);

  @override
  int get hashCode =>
      Object.hash(name, category, Object.hashAllUnordered(apps), photo);
}

@immutable
class RewardPolicy {
  const RewardPolicy({this.policy = '', this.contact = ''});

  final String policy;
  final String contact;

  RewardPolicy copyWith({String? policy, String? contact}) => RewardPolicy(
    policy: policy ?? this.policy,
    contact: contact ?? this.contact,
  );

  @override
  bool operator ==(Object other) =>
      other is RewardPolicy &&
      other.policy == policy &&
      other.contact == contact;

  @override
  int get hashCode => Object.hash(policy, contact);
}
