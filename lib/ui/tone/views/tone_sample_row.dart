import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show CustomSemanticsAction;

import '../../core/reply_inputs.dart';
import '../../core/reply_text_limit.dart';
import '../../core/reply_tokens.dart';
import '../view_models/tone_view_model.dart';

/// 직접 등록한 답글. 편집은 제자리에서, 삭제는 밀어서 버튼을 연 뒤에만 한다.
class ToneSampleRow extends StatefulWidget {
  const ToneSampleRow({
    super.key,
    required this.sample,
    required this.open,
    required this.onOpen,
    required this.onSave,
    required this.onDelete,
  });

  final ToneSample sample;
  final bool open;
  final ValueChanged<bool> onOpen;
  final ValueChanged<String> onSave;
  final VoidCallback onDelete;

  @override
  State<ToneSampleRow> createState() => _ToneSampleRowState();
}

class _ToneSampleRowState extends State<ToneSampleRow> {
  final _controller = TextEditingController();
  final _focus = FocusNode();
  bool _editing = false;
  double? _drag;

  @override
  void initState() {
    super.initState();
    _focus.addListener(_onFocus);
  }

  @override
  void dispose() {
    _focus.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _onFocus() {
    if (!_editing || _focus.hasFocus) return;
    setState(() => _editing = false);
    // 한글 조합 중 포커스를 잃으면 입력 길이 제한이 적용되기 전에 저장될 수 있다.
    final text = truncateReplyText(_controller.text, ToneState.maxLength);
    if (text != widget.sample.text) widget.onSave(text);
  }

  void _tap() {
    widget.onOpen(false);
    if (widget.open) return;
    _controller.value = TextEditingValue(
      text: widget.sample.text,
      selection: TextSelection.collapsed(offset: widget.sample.text.length),
    );
    setState(() => _editing = true);
    _focus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    if (_editing) {
      return TapRegion(
        onTapOutside: (_) => _focus.unfocus(),
        child: ReplyInputField(
          controller: _controller,
          focusNode: _focus,
          placeholder: '',
          keyboardType: TextInputType.text,
          onSubmitted: (_) => _focus.unfocus(),
          maxLines: null,
          maxLength: ToneState.maxLength,
          showCounter: false,
        ),
      );
    }
    final width = MediaQuery.textScalerOf(context).scale(14) * 2 + 36;
    final offset = _drag ?? (widget.open ? width : 0.0);
    return GestureDetector(
      onHorizontalDragUpdate: (event) => setState(() {
        _drag = ((_drag ?? offset) - event.delta.dx).clamp(0.0, width);
      }),
      onHorizontalDragCancel: () => setState(() => _drag = null),
      onHorizontalDragEnd: (event) {
        final speed = event.primaryVelocity ?? 0;
        widget.onOpen(
          speed.abs() > 100 ? speed < 0 : (_drag ?? offset) > width / 2,
        );
        setState(() => _drag = null);
      },
      child: ClipRect(
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: offset),
          duration: _drag == null
              ? const Duration(milliseconds: 180)
              : Duration.zero,
          curve: Curves.easeOut,
          builder: (context, dx, child) => Stack(
            children: [
              Transform.translate(offset: Offset(-dx, 0), child: child),
              if (dx > 0)
                Positioned(
                  right: dx - width,
                  top: 0,
                  bottom: 0,
                  width: width - 8,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      padding: EdgeInsets.zero,
                      backgroundColor: ReplyColors.error,
                      foregroundColor: ReplyColors.white,
                      shape: const RoundedRectangleBorder(
                        borderRadius: ReplyRadius.r14,
                      ),
                      textStyle: ReplyTextStyles.bodySBold,
                    ),
                    onPressed: widget.open ? widget.onDelete : null,
                    child: const Text('삭제'),
                  ),
                ),
            ],
          ),
          child: Semantics(
            button: true,
            customSemanticsActions: {
              const CustomSemanticsAction(label: '삭제 버튼 열기'): () =>
                  widget.onOpen(true),
            },
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _tap,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                decoration: BoxDecoration(
                  color: ReplyColors.white,
                  borderRadius: ReplyRadius.r14,
                  border: Border.all(color: ReplyColors.gray200),
                ),
                child: Text(widget.sample.text, style: ReplyTextStyles.bodyM),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
