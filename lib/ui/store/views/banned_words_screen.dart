import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:reply/ui/core/reply_buttons.dart';
import 'package:reply/ui/core/reply_icon.dart';
import 'package:reply/ui/core/reply_inputs.dart';
import 'package:reply/ui/core/reply_navigation.dart';
import 'package:reply/ui/core/reply_text_limit.dart';
import 'package:reply/ui/core/reply_tokens.dart';

import '../../history/widgets/reply_history_widgets.dart' show showReplyToast;
import '../view_models/banned_words_view_model.dart';
import 'store_form_scaffold.dart'
    show StoreErrorText, confirmDiscardStoreChanges;

class BannedWordsScreen extends ConsumerStatefulWidget {
  const BannedWordsScreen({super.key, required this.onBack});

  final VoidCallback onBack;

  @override
  ConsumerState<BannedWordsScreen> createState() => _BannedWordsScreenState();
}

class _BannedWordsScreenState extends ConsumerState<BannedWordsScreen> {
  final _controller = TextEditingController();
  final _focus = FocusNode();
  String? _error;
  bool _confirmingExit = false;
  ScaffoldFeatureController<SnackBar, SnackBarClosedReason>? _limitToast;

  BannedWordsViewModel get _model => ref.read(bannedWordsProvider.notifier);
  static const _fullHint = '더 추가할 수 없어요';

  @override
  void dispose() {
    _focus.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _showLimit() {
    if (_limitToast != null) return;
    final toast = showReplyToast(
      context,
      '최대 ${BannedWordsViewModel.maxCount}개까지 등록할 수 있어요.\n안 쓰는 항목을 지우고 추가해 주세요',
      aboveButton: true,
    );
    _limitToast = toast;
    toast.closed.whenComplete(() {
      if (_limitToast == toast) _limitToast = null;
    });
  }

  void _hideLimit() {
    _limitToast?.close();
    _limitToast = null;
  }

  bool _add(String input) {
    final result = _model.add(input);
    setState(() {
      _error = switch (result) {
        BannedWordAddResult.empty => '금지어를 입력해 주세요',
        BannedWordAddResult.tooLong =>
          '${BannedWordsViewModel.maxLength}자까지 쓸 수 있어요',
        BannedWordAddResult.duplicate => '이미 등록했어요',
        BannedWordAddResult.full || BannedWordAddResult.added => null,
      };
    });
    if (result == BannedWordAddResult.full) _showLimit();
    if (result != BannedWordAddResult.added) return false;
    _controller.clear();
    return true;
  }

  void _confirm(String input) {
    if (!_add(input)) return;
    if (ref.read(bannedWordsProvider).length >= BannedWordsViewModel.maxCount) {
      _focus.unfocus();
      _showLimit();
    }
  }

  void _remove(String word) {
    _hideLimit();
    _model.remove(word);
    if (word == _controller.text.trim()) setState(() => _error = null);
  }

  void _save() {
    if (_controller.text.trim().isNotEmpty && !_add(_controller.text)) return;
    _hideLimit();
    _model.save();
    widget.onBack();
  }

  bool get _hasChanges => _model.isDirty || _controller.text.trim().isNotEmpty;

  Future<void> _back() async {
    if (_confirmingExit) return;
    _hideLimit();
    if (_hasChanges) {
      _confirmingExit = true;
      final leave = await confirmDiscardStoreChanges(context);
      _confirmingExit = false;
      if (!mounted || !leave) return;
    }
    widget.onBack();
  }

  @override
  Widget build(BuildContext context) {
    final words = ref.watch(bannedWordsProvider);
    final full = words.length >= BannedWordsViewModel.maxCount;
    return ValueListenableBuilder(
      valueListenable: _controller,
      child: _screen(words, full),
      builder: (context, _, child) => PopScope(
        canPop: !_hasChanges,
        onPopInvokedWithResult: (didPop, _) {
          if (didPop) {
            _hideLimit();
          } else {
            _back();
          }
        },
        child: child!,
      ),
    );
  }

  Widget _screen(List<String> words, bool full) {
    return Scaffold(
      backgroundColor: ReplyColors.background,
      body: Column(
        children: [
          SafeArea(
            bottom: false,
            child: ReplyTopBar(title: '금지어 설정', onBack: _back),
          ),
          Expanded(
            child: ListView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
              children: [
                Semantics(
                  label: full ? _fullHint : null,
                  button: full ? true : null,
                  excludeSemantics: full,
                  onTap: full ? _showLimit : null,
                  child: GestureDetector(
                    onTap: full ? _showLimit : null,
                    child: ReplyInputField.add(
                      controller: _controller,
                      focusNode: _focus,
                      enabled: !full,
                      placeholder: full ? _fullHint : '금지어를 입력해 주세요',
                      maxLength: BannedWordsViewModel.maxLength,
                      onConfirm: _confirm,
                      onChanged: (_) {
                        if (_error != null) setState(() => _error = null);
                      },
                    ),
                  ),
                ),
                if (_error case final error?) ...[
                  const SizedBox(height: ReplySpacing.s8),
                  StoreErrorText(error),
                ],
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
                      _WordChip(word: word, onRemove: () => _remove(word)),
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
