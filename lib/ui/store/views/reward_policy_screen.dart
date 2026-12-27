import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../domain/models/store_info.dart';
import '../../core/reply_inputs.dart';
import '../view_models/reward_policy_view_model.dart';
import 'store_form_scaffold.dart';
import 'store_form_section.dart';

class RewardPolicyScreen extends ConsumerWidget {
  const RewardPolicyScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final viewModel = ref.read(rewardPolicyViewModelProvider.notifier);
    return StoreFormScaffold<RewardPolicy>(
      title: '보상 정책',
      draft: ref.watch(rewardPolicyViewModelProvider),
      onRetry: () => ref.invalidate(rewardPolicyViewModelProvider),
      onSave: viewModel.save,
      builder: (context, policy) => _RewardPolicyForm(
        initial: policy,
        onPolicyChanged: viewModel.changePolicy,
        onContactChanged: viewModel.changeContact,
      ),
    );
  }
}

class _RewardPolicyForm extends StatefulWidget {
  const _RewardPolicyForm({
    required this.initial,
    required this.onPolicyChanged,
    required this.onContactChanged,
  });

  final RewardPolicy initial;
  final ValueChanged<String> onPolicyChanged;
  final ValueChanged<String> onContactChanged;

  @override
  State<_RewardPolicyForm> createState() => _RewardPolicyFormState();
}

class _RewardPolicyFormState extends State<_RewardPolicyForm> {
  late final _policy = TextEditingController(text: widget.initial.policy);
  late final _contact = TextEditingController(text: widget.initial.contact);

  @override
  void dispose() {
    _policy.dispose();
    _contact.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: storeSectionGap,
    children: [
      StoreFormSection(
        label: '보상 정책',
        helper: '비워 두면 보상 약속 없이 사과와 개선 중심으로 들어가요.',
        child: ReplyInputField(
          controller: _policy,
          placeholder: '예) 누락되면 다음 주문 때 서비스로 챙겨 드려요',
          maxLength: rewardPolicyMaxLength,
          maxLines: null,
          onChanged: widget.onPolicyChanged,
        ),
      ),
      StoreFormSection(
        label: '가게 연락처',
        helper: '예) 불편을 드려 죄송해요. 리플리 카페 성수점 031-123-4567로 연락 주시면 바로 도와드릴게요.',
        child: ReplyInputField(
          controller: _contact,
          placeholder: '예) 0507-000-0000',
          maxLength: storeContactMaxLength,
          showCounter: false,
          // 하이픈이 있는 숫자 키보드를 연다.
          keyboardType: const TextInputType.numberWithOptions(signed: true),
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp('[0-9-]')),
          ],
          onChanged: widget.onContactChanged,
        ),
      ),
    ],
  );
}
