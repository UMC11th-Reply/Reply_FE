import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../domain/models/feedback.dart';
import '../../core/reply_buttons.dart';
import '../../core/reply_keyboard.dart';
import '../../core/reply_tokens.dart';
import '../view_models/feedback_view_model.dart';
import '../widgets/feedback_attachments.dart';
import '../widgets/feedback_choices.dart';
import '../widgets/feedback_text_area.dart';
import '../widgets/feedback_widgets.dart';

class FeedbackFormScreen extends ConsumerStatefulWidget {
  const FeedbackFormScreen({super.key, required this.type});
  final FeedbackType type;

  @override
  ConsumerState<FeedbackFormScreen> createState() => _FeedbackFormScreenState();
}

class _FeedbackFormScreenState extends ConsumerState<FeedbackFormScreen> {
  final _title = TextEditingController();
  final _body = TextEditingController();
  final _images = <Uint8List>[];
  FeedbackReason? _reason;
  Reproduction? _reproduction;
  bool _picking = false;
  String? _error;
  String? _requestId;

  void _edit([VoidCallback? update]) {
    setState(() {
      update?.call();
      _requestId = null;
      _error = null;
    });
  }

  FeedbackDraft get _draft => FeedbackDraft(
    type: widget.type,
    title: _title.text,
    body: _body.text,
    reason: _reason,
    reproduction: _reproduction,
    images: List.unmodifiable(_images),
  );

  @override
  void dispose() {
    _title.dispose();
    _body.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    if (_picking ||
        _images.length >= FeedbackDraft.imageLimit ||
        ref.read(feedbackSubmissionProvider)) {
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _picking = true;
      _error = null;
    });
    try {
      final image = await ref.read(screenshotPickerProvider)();
      if (mounted && image != null && ModalRoute.isCurrentOf(context) == true) {
        _edit(() => _images.add(image));
      }
    } catch (error) {
      if (!mounted || ModalRoute.isCurrentOf(context) != true) return;
      final denied =
          error is PlatformException &&
          const {
            'photo_access_denied',
            'photo_access_restricted',
            'photo_access_denied_without_prompt',
          }.contains(error.code);
      _error = denied
          ? '사진 접근이 제한되어 있어요. 설정에서 사진 권한을 확인해 주세요.'
          : '사진을 첨부하지 못했어요. 다시 선택해 주세요.';
    } finally {
      if (mounted) setState(() => _picking = false);
    }
  }

  Future<void> _submit() async {
    final draft = _draft;
    if (_picking || !draft.valid || ref.read(feedbackSubmissionProvider)) {
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() => _error = null);
    final requestId = _requestId ??= DateTime.now().microsecondsSinceEpoch
        .toString();
    try {
      final sent = await ref
          .read(feedbackSubmissionProvider.notifier)
          .send(draft, requestId: requestId);
      if (sent && mounted && ModalRoute.isCurrentOf(context) == true) {
        context.pop(true);
      }
    } catch (_) {
      if (mounted && ModalRoute.isCurrentOf(context) == true) {
        setState(() => _error = '전송하지 못했어요. 다시 보내 주세요.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final sending = ref.watch(feedbackSubmissionProvider);
    final busy = sending || _picking;
    final labelStyle = ReplyTextStyles.bodySBold.copyWith(
      color: ReplyColors.gray800,
    );
    final question = switch (widget.type) {
      FeedbackType.inquiry => '문의 내용',
      FeedbackType.bug => '어떤 오류였는지 설명해 주세요',
      FeedbackType.suggestion => '어떤 기능이 있으면 좋을까요?',
      FeedbackType.awkward => '자세히 알려 주세요 (선택)',
      FeedbackType.praise => '따뜻한 한마디는 Reply 팀에게 큰 힘이 돼요.',
    };
    final placeholder = switch (widget.type) {
      FeedbackType.awkward => '어색했던 답글이나 원하는 말투를 적어 주세요',
      FeedbackType.bug => '상황이나 의견을 자세히 적어 주세요',
      _ => '궁금한 점이나 불편한 점을 자세히 적어 주세요',
    };
    return DismissKeyboardOnTap(
      child: FeedbackPage(
        title: widget.type.label,
        busy: busy,
        footer: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_error case final error?)
                Semantics(
                  liveRegion: true,
                  child: Text(
                    error,
                    style: ReplyTextStyles.caption.copyWith(
                      color: ReplyColors.error,
                    ),
                  ),
                ),
              ReplyButton.primary(
                label: sending ? '보내는 중' : '보내기',
                onPressed: !busy && _draft.valid ? _submit : null,
              ),
            ],
          ),
        ),
        child: AbsorbPointer(
          absorbing: busy,
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.all(ReplySpacing.s20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: ReplySpacing.s10,
              children: [
                if (widget.type == FeedbackType.bug) ...[
                  Text('같은 행동을 하면 항상 나타나는 오류인가요?', style: labelStyle),
                  ReproductionSelector(
                    value: _reproduction,
                    onChanged: (value) => _edit(() => _reproduction = value),
                  ),
                  const SizedBox(height: ReplySpacing.s14),
                ],
                if (widget.type == FeedbackType.awkward) ...[
                  Text('어떤 점이 어색했나요?', style: labelStyle),
                  Wrap(
                    spacing: ReplySpacing.s8,
                    runSpacing: ReplySpacing.s8,
                    children: [
                      for (final reason in FeedbackReason.values)
                        ReplySelectChip(
                          label: reason.label,
                          selected: reason == _reason,
                          onSelected: (checked) =>
                              _edit(() => _reason = checked ? reason : null),
                        ),
                    ],
                  ),
                  const SizedBox(height: ReplySpacing.s8),
                ],
                Text(question, style: labelStyle),
                FeedbackTextArea(
                  title: _title,
                  body: _body,
                  placeholder: placeholder,
                  onChanged: _edit,
                ),
                if (widget.type == FeedbackType.bug) ...[
                  const SizedBox(height: ReplySpacing.s14),
                  Wrap(
                    spacing: ReplySpacing.s6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text('스크린샷', style: labelStyle),
                      Text(
                        '선택',
                        style: ReplyTextStyles.caption.copyWith(
                          color: ReplyColors.gray400,
                        ),
                      ),
                    ],
                  ),
                  FeedbackAttachments(
                    images: _images,
                    onAdd: _pick,
                    onDelete: (image) => _edit(() => _images.remove(image)),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
