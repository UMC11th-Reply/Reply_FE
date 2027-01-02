import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../domain/models/store_info.dart';
import '../view_models/store_profile_view_model.dart';
import 'store_form_scaffold.dart';
import 'store_form_section.dart';
import 'store_profile_form.dart';
import 'store_profile_photo.dart';

class StoreProfileScreen extends ConsumerWidget {
  const StoreProfileScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final viewModel = ref.read(storeProfileViewModelProvider.notifier);
    return StoreFormScaffold<StoreProfile>(
      title: '가게 프로필',
      draft: ref.watch(storeProfileViewModelProvider),
      onRetry: () => ref
        ..invalidate(storeProfileViewModelProvider)
        ..invalidate(savedStoreProfileProvider),
      onSave: viewModel.save,
      savedMessage: '저장했어요',
      builder: (context, profile) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: storeSectionGap,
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
          ),
        ],
      ),
    );
  }
}
