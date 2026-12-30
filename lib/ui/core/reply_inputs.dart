import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'reply_buttons.dart';
import 'reply_icon.dart';
import 'reply_tokens.dart';

bool _exceedsLimit(int count, int? limit) =>
    limit != null && limit != TextField.noMaxLength && count > limit;

enum _FieldKind { standard, add, search }

/// controller와 외부에서 전달한 focusNode는 호출자가 관리한다.
class ReplyInputField extends StatefulWidget {
  const ReplyInputField({
    super.key,
    required this.controller,
    required this.placeholder,
    this.focusNode,
    this.maxLength,
    this.showCounter = true,
    this.counterBuilder,
    this.onChanged,
    this.onSubmitted,
    this.maxLines = 1,
    this.keyboardType,
    this.inputFormatters = const [],
    this.inlineCounter = false,
  }) : _kind = _FieldKind.standard,
       enabled = true;

  const ReplyInputField.add({
    super.key,
    required this.controller,
    required this.placeholder,
    required int this.maxLength,
    required ValueChanged<String> onConfirm,
    this.focusNode,
    this.counterBuilder,
    this.onChanged,
    this.enabled = true,
  }) : _kind = _FieldKind.add,
       keyboardType = null,
       inputFormatters = const [],
       showCounter = true,
       inlineCounter = false,
       maxLines = 1,
       onSubmitted = onConfirm;

  const ReplyInputField.search({
    super.key,
    required this.controller,
    required this.placeholder,
    required ValueChanged<String> onSearch,
    this.focusNode,
    this.onChanged,
  }) : _kind = _FieldKind.search,
       enabled = true,
       keyboardType = null,
       inputFormatters = const [],
       showCounter = false,
       inlineCounter = false,
       maxLines = 1,
       counterBuilder = null,
       maxLength = null,
       onSubmitted = onSearch;

  final _FieldKind _kind;
  final TextEditingController controller;
  final String placeholder;
  final FocusNode? focusNode;
  final int? maxLength;
  final int? maxLines;
  final bool showCounter;

  /// 글자 수를 입력칸 아래 대신 오른쪽에 보여 준다.
  final bool inlineCounter;
  final String Function(int count)? counterBuilder;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final TextInputType? keyboardType;
  final List<TextInputFormatter> inputFormatters;
  final bool enabled;

  @override
  State<ReplyInputField> createState() => _ReplyInputFieldState();
}

class _ReplyInputFieldState extends State<ReplyInputField> {
  final _localFocus = FocusNode();
  FocusNode get _focus => widget.focusNode ?? _localFocus;

  @override
  void dispose() {
    _localFocus.dispose();
    super.dispose();
  }

  void _submit(String value) {
    if (_exceedsLimit(value.characters.length, widget.maxLength)) return;
    if (widget._kind != _FieldKind.standard && value.isEmpty) return;
    widget.onSubmitted?.call(value);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([widget.controller, _focus]),
    builder: (context, _) {
      final standard = widget._kind == _FieldKind.standard;
      final search = widget._kind == _FieldKind.search;
      final focused = _focus.hasFocus;
      final value = widget.controller.text;
      final count = value.characters.length;
      final limit = widget.maxLength;
      final radius = search ? ReplyRadius.r12 : ReplyRadius.r14;
      final double height = search ? 44 : 52;
      final counter = Text(
        widget.counterBuilder?.call(count) ??
            (limit == null ? '$count' : '$count/$limit'),
        style: ReplyTextStyles.caption.copyWith(color: ReplyColors.gray400),
      );
      final editor = TextField(
        controller: widget.controller,
        focusNode: _focus,
        enabled: widget.enabled,
        keyboardType: widget.keyboardType,
        onChanged: widget.onChanged,
        onSubmitted: _submit,
        textInputAction: search ? TextInputAction.search : null,
        maxLines: widget.maxLines,
        inputFormatters: [
          ...widget.inputFormatters,
          if (limit != null)
            LengthLimitingTextInputFormatter(
              limit,
              maxLengthEnforcement:
                  MaxLengthEnforcement.truncateAfterCompositionEnds,
            ),
        ],
        cursorColor: ReplyColors.main500,
        cursorWidth: 2,
        cursorHeight: standard ? 22 : 20,
        style: ReplyTextStyles.bodyM.copyWith(color: ReplyColors.black),
        decoration: InputDecoration(
          isCollapsed: true,
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          hintText: focused ? null : widget.placeholder,
          hintStyle: ReplyTextStyles.bodyM.copyWith(color: ReplyColors.gray400),
          hintMaxLines: 1,
        ),
      );

      final field = GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTap: widget.enabled ? _focus.requestFocus : null,
        child: Container(
          constraints: standard ? null : BoxConstraints(minHeight: height),
          padding: EdgeInsets.symmetric(
            horizontal: search ? ReplySpacing.s14 : ReplySpacing.s16,
            vertical: standard ? ReplySpacing.s14 : 0,
          ),
          decoration: BoxDecoration(
            color: widget.enabled ? ReplyColors.white : ReplyColors.gray100,
            borderRadius: radius,
            border: Border.all(
              color: focused ? ReplyColors.main500 : ReplyColors.gray200,
              width: focused || !widget.enabled ? 1.5 : 1,
            ),
          ),
          child: standard && !widget.inlineCounter
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  spacing: ReplySpacing.s8,
                  children: [editor, if (widget.showCounter) counter],
                )
              : Row(
                  spacing: ReplySpacing.s8,
                  children: [
                    if (search) const ReplyIcon(ReplyGlyph.search),
                    Expanded(child: editor),
                    if (widget.showCounter) counter,
                  ],
                ),
        ),
      );
      if (standard) return field;
      return TextFieldTapRegion(
        child: Row(
          spacing: ReplySpacing.s8,
          children: [
            Expanded(child: field),
            if (focused)
              TextButton(
                onPressed: value.isEmpty || _exceedsLimit(count, limit)
                    ? null
                    : () => _submit(widget.controller.text),
                style: TextButton.styleFrom(
                  minimumSize: Size(search ? 60 : 64, height),
                  padding: EdgeInsets.zero,
                  shape: RoundedRectangleBorder(borderRadius: radius),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  foregroundColor: ReplyColors.white,
                  disabledForegroundColor: ReplyColors.white,
                  disabledBackgroundColor: ReplyColors.gray200,
                  backgroundColor: search
                      ? ReplyColors.black
                      : ReplyColors.main500,
                  textStyle: ReplyTextStyles.bodySBold,
                ),
                child: Text(search ? '검색' : '확인'),
              ),
          ],
        ),
      );
    },
  );
}

class ReplyPhraseRow extends StatelessWidget {
  const ReplyPhraseRow.display({
    super.key,
    required String this._text,
    required VoidCallback onEdit,
  }) : _secondary = onEdit,
       _submit = null,
       _controller = null,
       _editing = false,
       _placeholder = null,
       _limit = null,
       onCancel = null,
       focusNode = null;

  const ReplyPhraseRow.create({
    super.key,
    required TextEditingController this._controller,
    required String this._placeholder,
    required int maxLength,
    required VoidCallback onCancel,
    required ValueChanged<String> onAdd,
    this.focusNode,
  }) : _limit = maxLength,
       _secondary = onCancel,
       onCancel = null,
       _submit = onAdd,
       _editing = false,
       _text = null;

  const ReplyPhraseRow.edit({
    super.key,
    required TextEditingController this._controller,
    required String this._placeholder,
    required int maxLength,
    required VoidCallback onDelete,
    required ValueChanged<String> onSave,
    this.onCancel,
    this.focusNode,
  }) : _limit = maxLength,
       _secondary = onDelete,
       _submit = onSave,
       _editing = true,
       _text = null;

  final String? _text;
  final String? _placeholder;
  final TextEditingController? _controller;
  final int? _limit;
  final VoidCallback _secondary;
  final ValueChanged<String>? _submit;
  final bool _editing;

  /// 수정할 때 [삭제]와 [저장] 사이에 [취소]를 더한다.
  final VoidCallback? onCancel;
  final FocusNode? focusNode;

  bool _canSubmit(String value) =>
      value.trim().isNotEmpty &&
      !_exceedsLimit(value.characters.length, _limit);

  void _submitPhrase() {
    final text = _controller!.text;
    if (_canSubmit(text)) _submit!(text);
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (controller == null) {
      return DecoratedBox(
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: ReplyColors.gray100)),
        ),
        child: Padding(
          padding: const EdgeInsets.only(bottom: 1),
          child: Row(
            spacing: ReplySpacing.s12,
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: ReplySpacing.s16,
                  ),
                  child: Text(
                    _text!,
                    style: ReplyTextStyles.bodyM.copyWith(
                      color: ReplyColors.black,
                    ),
                  ),
                ),
              ),
              TextButton(
                style: TextButton.styleFrom(
                  minimumSize: const Size(0, 44),
                  padding: EdgeInsets.zero,
                  foregroundColor: ReplyColors.gray400,
                  textStyle: ReplyTextStyles.bodySMedium,
                ),
                onPressed: _secondary,
                child: const Text('수정'),
              ),
            ],
          ),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: ReplySpacing.s12),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        spacing: ReplySpacing.s10,
        children: [
          ReplyInputField(
            controller: controller,
            focusNode: focusNode,
            placeholder: _placeholder!,
            maxLength: _limit,
            maxLines: null,
          ),
          Wrap(
            spacing: ReplySpacing.s8,
            runSpacing: ReplySpacing.s8,
            children: [
              ReplyButton.pill(
                label: _editing ? '삭제' : '취소',
                onPressed: _secondary,
              ),
              if (onCancel != null)
                ReplyButton.pill(label: '취소', onPressed: onCancel),
              ValueListenableBuilder(
                valueListenable: controller,
                builder: (context, value, _) => ReplyButton.pill(
                  label: _editing ? '저장' : '추가',
                  type: ReplyPillType.dark,
                  onPressed: _canSubmit(value.text) ? _submitPhrase : null,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
