import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/repositories/store_repository.dart';
import '../../../domain/models/store_info.dart';
import '../../core/app_resume.dart';
import '../../core/reply_text_limit.dart';
import 'store_draft_view_model.dart';

class StoreProfileViewModel extends StoreDraftViewModel<StoreProfile> {
  @override
  Future<StoreProfile> load() =>
      ref.watch(storeRepositoryProvider).fetchProfile();

  @override
  Future<void> persist(StoreProfile value) async {
    try {
      await ref.read(storeRepositoryProvider).saveProfile(value);
    } finally {
      // 사진만 올리지 못해도 이름과 업종은 바뀌어 있다.
      if (ref.mounted) ref.invalidate(savedStoreProfileProvider);
    }
  }

  @override
  StoreProfile normalize(StoreProfile value) =>
      value.copyWith(name: value.name.trim());

  @override
  bool isValid(StoreProfile value) =>
      value.name.isNotEmpty &&
      replyTextLength(value.name) <= storeNameMaxLength &&
      value.category != null;

  void changeName(String name) => edit((value) => value.copyWith(name: name));

  /// null이면 사진을 지우고 업종 아이콘으로 돌아간다.
  void changePhoto(Uint8List? bytes) => edit(
    (value) => value.copyWith(
      photo: () => bytes == null ? null : PickedStorePhoto(bytes),
    ),
  );

  /// 새 업종에 없는 앱만 선택을 푼다.
  void selectCategory(StoreCategory category) => edit(
    (value) => value.copyWith(
      category: category,
      apps: value.apps.intersection(category.reviewApps.toSet()),
    ),
  );

  void toggleApp(ReviewApp app) => edit(
    (value) => value.copyWith(
      apps: value.apps.contains(app)
          ? value.apps.difference({app})
          : {...value.apps, app},
    ),
  );
}

/// 온보딩은 아직 가게 정보가 없는 상태라 빈 값에서 시작한다.
class OnboardingStoreViewModel extends StoreProfileViewModel {
  @override
  Future<StoreProfile> load() async => const StoreProfile();
}

/// 홈과 마이에 보여 줄 저장된 가게 정보. 고치는 중인 값은 섞이지 않는다.
final savedStoreProfileProvider = FutureProvider.autoDispose<StoreProfile>((
  ref,
) {
  // 불러오지 못했으면 앱으로 돌아올 때 다시 불러온다.
  ref.watch(appResumeProvider);
  return ref.watch(storeRepositoryProvider).fetchProfile();
}, retry: (_, _) => null);

final storeProfileViewModelProvider =
    AsyncNotifierProvider.autoDispose<
      StoreProfileViewModel,
      StoreDraft<StoreProfile>
    >(StoreProfileViewModel.new, retry: (_, _) => null);

final onboardingStoreViewModelProvider =
    AsyncNotifierProvider.autoDispose<
      OnboardingStoreViewModel,
      StoreDraft<StoreProfile>
    >(OnboardingStoreViewModel.new, retry: (_, _) => null);
