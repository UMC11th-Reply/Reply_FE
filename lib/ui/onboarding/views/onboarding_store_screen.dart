import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../domain/models/store_info.dart';
import '../../core/reply_buttons.dart';
import '../../core/reply_keyboard.dart';
import '../../core/reply_tokens.dart';
import '../../store/view_models/store_profile_view_model.dart';
import '../../store/views/store_form_scaffold.dart';
import '../../store/views/store_profile_form.dart';
import '../../store/views/store_profile_photo.dart';

const _titleBottomGap = 28.0;

/// [onFinished]는 저장했거나 건너뛰었을 때 다음 단계로 보낸다.
class OnboardingStoreScreen extends ConsumerWidget {
  const OnboardingStoreScreen({super.key, required this.onFinished});
  final VoidCallback onFinished;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final viewModel = ref.read(onboardingStoreViewModelProvider.notifier);
    final draft = ref.watch(onboardingStoreViewModelProvider).value;
    final profile = draft?.value ?? const StoreProfile();
    return Scaffold(
      backgroundColor: ReplyColors.background,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(
                  ReplySpacing.s24,
                  ReplySpacing.s16,
                  ReplySpacing.s24,
                  ReplySpacing.s24,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      '가게 정보를\n등록해주세요',
                      style: ReplyTextStyles.titleSBold.copyWith(
                        color: ReplyColors.black,
                      ),
                    ),
                    const SizedBox(height: ReplySpacing.s8),
                    Text(
                      '답글에 가게 이름이 자연스럽게 들어가요',
                      style: ReplyTextStyles.bodyM.copyWith(
                        color: ReplyColors.gray600,
                      ),
                    ),
                    const SizedBox(height: _titleBottomGap),
                    StoreFormLock(
                      locked: draft?.isSaving ?? false,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: ReplySpacing.s24,
                        children: [
                          StoreProfilePhotoField(
                            profile: profile,
                            onChanged: viewModel.changePhoto,
                          ),
                          StoreProfileForm(
                            profile: profile,
                            onNameChanged: viewModel.changeName,
                            onCategorySelected: viewModel.selectCategory,
                            onAppToggled: viewModel.toggleApp,
                            sectionGap: ReplySpacing.s24,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            StoreFormBottom(
              padding: const EdgeInsets.fromLTRB(
                ReplySpacing.s16,
                ReplySpacing.s8,
                ReplySpacing.s16,
                0,
              ),
              bottomInset: formBottomInset(context),
              saveFailed: draft?.saveFailed ?? false,
              children: [
                ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 44),
                  child: ReplyButton.simple(
                    label: '건너뛰기',
                    onPressed: draft?.isSaving ?? false ? null : onFinished,
                  ),
                ),
                const SizedBox(height: ReplySpacing.s4),
                ReplyButton.purple(
                  label: '저장하고 시작하기',
                  onPressed: draft?.canSave ?? false
                      ? () async {
                          FocusScope.of(context).unfocus();
                          if (await viewModel.save() && context.mounted) {
                            onFinished();
                          }
                        }
                      : null,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
