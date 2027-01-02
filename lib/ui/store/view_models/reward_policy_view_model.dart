import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/repositories/store_repository.dart';
import '../../../domain/models/store_info.dart';
import '../../core/reply_text_limit.dart';
import 'store_draft_view_model.dart';

class RewardPolicyViewModel extends StoreDraftViewModel<RewardPolicy> {
  @override
  Future<RewardPolicy> load() =>
      ref.watch(storeRepositoryProvider).fetchRewardPolicy();

  @override
  Future<void> persist(RewardPolicy value) =>
      ref.read(storeRepositoryProvider).saveRewardPolicy(value);

  @override
  RewardPolicy normalize(RewardPolicy value) => RewardPolicy(
    // 답글에 한 줄로 들어가도록 줄바꿈을 띄어쓰기로 바꾼다.
    policy: value.policy.trim().replaceAll(RegExp(r'\s*\n\s*'), ' '),
    contact: value.contact.trim(),
  );

  @override
  bool isValid(RewardPolicy value) =>
      replyTextLength(value.policy) <= rewardPolicyMaxLength &&
      value.contact.length <= storeContactMaxLength;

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
