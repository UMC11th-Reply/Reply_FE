import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/repositories/store_repository.dart';
import '../../../domain/models/store_info.dart';
import 'store_draft_view_model.dart';

class StoreProfileViewModel extends StoreDraftViewModel<StoreProfile> {
  @override
  Future<StoreProfile> load() =>
      ref.watch(storeRepositoryProvider).fetchProfile();

  @override
  Future<void> persist(StoreProfile value) =>
      ref.read(storeRepositoryProvider).saveProfile(value);

  @override
  StoreProfile normalize(StoreProfile value) =>
      value.copyWith(name: value.name.trim());

  @override
  bool isValid(StoreProfile value) =>
      value.name.isNotEmpty && value.category != null;

  void changeName(String name) => edit((value) => value.copyWith(name: name));

  void selectCategory(StoreCategory category) =>
      edit((value) => value.copyWith(category: category));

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
