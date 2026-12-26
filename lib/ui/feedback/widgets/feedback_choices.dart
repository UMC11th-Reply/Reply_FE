import 'package:flutter/material.dart';

import '../../../domain/models/feedback.dart';
import '../../core/reply_tokens.dart';

class ReproductionSelector extends StatelessWidget {
  const ReproductionSelector({
    super.key,
    required this.value,
    required this.onChanged,
  });
  final Reproduction? value;
  final ValueChanged<Reproduction> onChanged;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(ReplySpacing.s4),
    decoration: const BoxDecoration(
      color: ReplyColors.gray100,
      borderRadius: ReplyRadius.r12,
    ),
    child: IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: ReplySpacing.s2,
        children: [
          for (final option in Reproduction.values)
            Expanded(child: _option(option)),
        ],
      ),
    ),
  );

  Widget _option(Reproduction option) {
    final selected = value == option;
    return Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: selected ? null : () => onChanged(option),
        child: Container(
          constraints: const BoxConstraints(minHeight: 40),
          alignment: Alignment.center,
          decoration: selected
              ? BoxDecoration(
                  color: ReplyColors.white,
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x14000000),
                      offset: Offset(0, 1),
                      blurRadius: 2,
                    ),
                  ],
                )
              : null,
          child: Text(
            option.label,
            textAlign: TextAlign.center,
            style: selected
                ? ReplyTextStyles.bodySBold.copyWith(color: ReplyColors.black)
                : ReplyTextStyles.bodySMedium.copyWith(
                    color: ReplyColors.gray600,
                  ),
          ),
        ),
      ),
    );
  }
}
