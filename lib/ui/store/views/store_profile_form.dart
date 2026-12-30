import 'package:flutter/material.dart';

import '../../../domain/models/store_info.dart';
import '../../core/reply_buttons.dart';
import '../../core/reply_inputs.dart';
import '../../core/reply_tokens.dart';
import 'store_form_section.dart';

/// 가게 프로필 수정과 온보딩이 함께 쓰는 입력 항목.
class StoreProfileForm extends StatefulWidget {
  const StoreProfileForm({
    super.key,
    required this.profile,
    required this.onNameChanged,
    required this.onCategorySelected,
    required this.onAppToggled,
    this.sectionGap = storeSectionGap,
  });

  final StoreProfile profile;
  final ValueChanged<String> onNameChanged;
  final ValueChanged<StoreCategory> onCategorySelected;
  final ValueChanged<ReviewApp> onAppToggled;
  final double sectionGap;

  @override
  State<StoreProfileForm> createState() => _StoreProfileFormState();
}

class _StoreProfileFormState extends State<StoreProfileForm> {
  late final _name = TextEditingController(text: widget.profile.name);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: widget.sectionGap,
    children: [
      StoreFormSection(
        label: '가게 이름',
        isRequired: true,
        child: ReplyInputField(
          controller: _name,
          placeholder: '예) 리플리 카페',
          maxLength: storeNameMaxLength,
          onChanged: widget.onNameChanged,
        ),
      ),
      StoreFormSection(
        label: '업종',
        isRequired: true,
        child: Wrap(
          spacing: ReplySpacing.s8,
          runSpacing: ReplySpacing.s8,
          children: [
            for (final category in StoreCategory.values)
              ReplySelectChip(
                label: category.label,
                selected: widget.profile.category == category,
                onSelected: (_) => widget.onCategorySelected(category),
              ),
          ],
        ),
      ),
      if (widget.profile.category case final category?)
        StoreFormSection(
          label: '리뷰 받는 앱',
          hint: '복수 선택',
          child: Wrap(
            spacing: ReplySpacing.s8,
            runSpacing: ReplySpacing.s8,
            children: [
              for (final app in category.reviewApps)
                ReplySelectChip(
                  label: app.label,
                  selected: widget.profile.apps.contains(app),
                  onSelected: (_) => widget.onAppToggled(app),
                ),
            ],
          ),
        ),
    ],
  );
}
