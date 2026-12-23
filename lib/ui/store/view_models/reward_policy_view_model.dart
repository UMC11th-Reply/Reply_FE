import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/repositories/store_repository.dart';
import '../../../domain/models/store_info.dart';
import 'store_draft_view_model.dart';

class RewardPolicyViewModel extends StoreDraftViewModel<RewardPolicy> {
  @override
  Future<RewardPolicy> load() =>
      ref.watch(storeRepositoryProvider).fetchRewardPolicy();

  @override
  Future<void> persist(RewardPolicy value) =>
      ref.read(storeRepositoryProvider).saveRewardPolicy(value);

  @override
  RewardPolicy normalize(RewardPolicy value) =>
      RewardPolicy(policy: value.policy.trim(), contact: value.contact.trim());

  void changePolicy(String policy) =>
      edit((value) => value.copyWith(policy: policy));

  void changeContact(String contact) =>
      edit((value) => value.copyWith(contact: contact));
}

final rewardPolicyViewModelProvider =
    AsyncNotifierProvider.autoDispose<
      RewardPolicyViewModel,
      StoreDraft<RewardPolicy>
    >(RewardPolicyViewModel.new, retry: (_, _) => null);
