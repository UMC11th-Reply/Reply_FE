import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../domain/models/feedback.dart';
import '../../core/reply_tokens.dart';

class FeedbackTextArea extends StatelessWidget {
  const FeedbackTextArea({
    super.key,
    required this.title,
    required this.body,
    required this.placeholder,
    required this.onChanged,
  });
  final TextEditingController title;
  final TextEditingController body;
  final String placeholder;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(16) / 16;
    return Focus(
      canRequestFocus: false,
      child: Builder(
        builder: (context) {
          final active = Focus.of(context).hasFocus;
          return Container(
            height: 228 + 100 * (scale - 1).clamp(0, double.infinity),
            decoration: const BoxDecoration(
              color: ReplyColors.white,
              borderRadius: ReplyRadius.r14,
            ),
            foregroundDecoration: BoxDecoration(
              borderRadius: ReplyRadius.r14,
              border: Border.all(
                color: active ? ReplyColors.main500 : ReplyColors.gray200,
                width: active ? 1.5 : 1,
                strokeAlign: BorderSide.strokeAlignInside,
              ),
            ),
            padding: const EdgeInsets.symmetric(
              horizontal: ReplySpacing.s16,
              vertical: ReplySpacing.s14,
            ),
            child: Column(
              spacing: ReplySpacing.s8,
              children: [
                Row(
                  spacing: ReplySpacing.s8,
                  children: [
                    Expanded(
                      child: _field(
                        title,
                        '제목을 입력해 주세요',
                        FeedbackDraft.titleLimit,
                        singleLine: true,
                      ),
                    ),
                    _counter(title, FeedbackDraft.titleLimit),
                  ],
                ),
                const Divider(
                  height: 1,
                  thickness: 1,
                  color: ReplyColors.gray100,
                ),
                Expanded(
                  child: _field(body, placeholder, FeedbackDraft.bodyLimit),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: _counter(body, FeedbackDraft.bodyLimit),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _counter(TextEditingController controller, int limit) {
    final count = FeedbackDraft.lengthOf(controller.text);
    return Text(
      '$count/$limit',
      style: ReplyTextStyles.caption.copyWith(
        color: count > limit ? ReplyColors.error : ReplyColors.gray400,
      ),
    );
  }

  Widget _field(
    TextEditingController controller,
    String hint,
    int limit, {
    bool singleLine = false,
  }) {
    final style = singleLine
        ? ReplyTextStyles.bodyMMedium
        : ReplyTextStyles.bodyM;
    return TextField(
      controller: controller,
      onChanged: (_) => onChanged(),
      style: style.copyWith(color: ReplyColors.black),
      cursorColor: ReplyColors.main500,
      expands: !singleLine,
      minLines: singleLine ? 1 : null,
      maxLines: singleLine ? 1 : null,
      textInputAction: singleLine
          ? TextInputAction.next
          : TextInputAction.newline,
      textAlignVertical: TextAlignVertical.top,
      inputFormatters: [
        LengthLimitingTextInputFormatter(
          limit,
          maxLengthEnforcement:
              MaxLengthEnforcement.truncateAfterCompositionEnds,
        ),
      ],
      decoration:
          InputDecoration.collapsed(
            hintText: hint,
            hintStyle: style.copyWith(color: ReplyColors.gray400),
          ).copyWith(
            hintMaxLines: singleLine ? 1 : 4,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
          ),
    );
  }
}
