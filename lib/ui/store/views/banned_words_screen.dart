import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:reply/ui/core/reply_buttons.dart';
import 'package:reply/ui/core/reply_icon.dart';
import 'package:reply/ui/core/reply_inputs.dart';
import 'package:reply/ui/core/reply_navigation.dart';
import 'package:reply/ui/core/reply_text_limit.dart';
import 'package:reply/ui/core/reply_tokens.dart';

import '../view_models/banned_words_view_model.dart';

class BannedWordsScreen extends ConsumerStatefulWidget {
  const BannedWordsScreen({super.key, required this.onBack});

  final VoidCallback onBack;

  @override
  ConsumerState<BannedWordsScreen> createState() => _BannedWordsScreenState();
}

class _BannedWordsScreenState extends ConsumerState<BannedWordsScreen> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _confirm(String value) {
    ref.read(bannedWordsProvider.notifier).add(value);
    _controller.clear();
  }

  void _save() {
    final model = ref.read(bannedWordsProvider.notifier);
    model.add(_controller.text);
    model.save();
    widget.onBack();
  }

  @override
  Widget build(BuildContext context) {
    final words = ref.watch(bannedWordsProvider);
    return Scaffold(
      backgroundColor: ReplyColors.background,
      body: Column(
        children: [
          SafeArea(
            bottom: false,
            child: ReplyTopBar(title: '금지어 설정', onBack: widget.onBack),
          ),
          Expanded(
            child: ListView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
              children: [
                ReplyInputField.add(
                  controller: _controller,
                  placeholder: '금지어를 입력해 주세요',
                  maxLength: BannedWordsViewModel.maxLength,
                  onConfirm: _confirm,
                ),
                const SizedBox(height: 24),
                Wrap(
                  spacing: 4,
                  children: [
                    Text(
                      '등록한 금지어',
                      style: ReplyTextStyles.bodySBold.copyWith(
                        color: ReplyColors.gray800,
                      ),
                    ),
                    Text(
                      '${words.length}',
                      style: ReplyTextStyles.bodySBold.copyWith(
                        color: ReplyColors.main500,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final word in words)
                      _WordChip(
                        word: word,
                        onRemove: () =>
                            ref.read(bannedWordsProvider.notifier).remove(word),
                      ),
                  ],
                ),
              ],
            ),
          ),
          ColoredBox(
            color: ReplyColors.white,
            child: SafeArea(
              top: false,
              minimum: const EdgeInsets.fromLTRB(20, 12, 20, 12),
              child: SizedBox(
                width: double.infinity,
                child: ValueListenableBuilder(
                  valueListenable: _controller,
                  builder: (context, value, _) => ReplyButton.primary(
                    label: '저장',
                    onPressed:
                        replyTextLength(value.text) >
                            BannedWordsViewModel.maxLength
                        ? null
                        : _save,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _WordChip extends StatelessWidget {
  const _WordChip({required this.word, required this.onRemove});

  final String word;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: ReplyColors.errorLight,
      borderRadius: ReplyRadius.r20,
      child: Padding(
        padding: const EdgeInsets.only(left: 14),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 9),
                child: Text(
                  word,
                  style: ReplyTextStyles.bodySMedium.copyWith(
                    color: ReplyColors.error,
                  ),
                ),
              ),
            ),
            Semantics(
              label: '$word 삭제',
              button: true,
              child: InkWell(
                borderRadius: ReplyRadius.r20,
                onTap: onRemove,
                child: const Padding(
                  padding: EdgeInsets.fromLTRB(6, 12, 10, 12),
                  child: ReplyIcon(
                    ReplyGlyph.close,
                    size: 14,
                    color: ReplyColors.error,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
