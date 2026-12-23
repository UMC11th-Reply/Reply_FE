import 'package:flutter/foundation.dart';

enum StoreCategory {
  korean('한식'),
  chinese('중식'),
  chicken('치킨'),
  pizza('피자'),
  cafe('카페, 디저트'),
  snack('분식'),
  beauty('네일, 뷰티'),
  etc('기타');

  const StoreCategory(this.label);
  final String label;
}

enum ReviewApp {
  baemin('배민'),
  coupangEats('쿠팡이츠'),
  yogiyo('요기요'),
  ddangyo('땡겨요'),
  naverPlace('네이버 플레이스'),
  etc('기타');

  const ReviewApp(this.label);
  final String label;
}

@immutable
class StoreProfile {
  const StoreProfile({this.name = '', this.category, this.apps = const {}});

  final String name;
  final StoreCategory? category;
  final Set<ReviewApp> apps;

  StoreProfile copyWith({
    String? name,
    StoreCategory? category,
    Set<ReviewApp>? apps,
  }) => StoreProfile(
    name: name ?? this.name,
    category: category ?? this.category,
    apps: apps ?? this.apps,
  );

  @override
  bool operator ==(Object other) =>
      other is StoreProfile &&
      other.name == name &&
      other.category == category &&
      setEquals(other.apps, apps);

  @override
  int get hashCode =>
      Object.hash(name, category, Object.hashAllUnordered(apps));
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
