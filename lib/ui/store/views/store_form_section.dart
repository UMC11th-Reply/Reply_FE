import 'package:flutter/material.dart';

import '../../core/reply_tokens.dart';

const storeSectionGap = 32.0;

/// 입력 항목 하나. 이름표, 입력 영역, 도움말을 차례로 보여 준다.
class StoreFormSection extends StatelessWidget {
  const StoreFormSection({
    super.key,
    required this.label,
    required this.child,
    this.isRequired = false,
    this.hint,
    this.helper,
  });

  final String label;
  final Widget child;
  final bool isRequired;
  final String? hint;
  final String? helper;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: ReplySpacing.s10,
    children: [
      Wrap(
        spacing: ReplySpacing.s4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(
            label,
            style: ReplyTextStyles.bodySBold.copyWith(
              color: ReplyColors.gray800,
            ),
          ),
          if (isRequired)
            Text(
              '*',
              semanticsLabel: '필수',
              style: ReplyTextStyles.captionBold.copyWith(
                color: ReplyColors.main500,
              ),
            ),
          if (hint case final hint?)
            Text(
              hint,
              style: ReplyTextStyles.caption.copyWith(
                color: ReplyColors.gray400,
              ),
            ),
        ],
      ),
      child,
      if (helper case final helper?)
        Text(
          helper,
          style: ReplyTextStyles.caption.copyWith(color: ReplyColors.gray400),
        ),
    ],
  );
}
