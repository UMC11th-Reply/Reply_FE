import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/reply_buttons.dart';
import '../../core/reply_feedback.dart';
import '../../core/reply_inputs.dart';
import '../../core/reply_tokens.dart';
import '../view_models/notice_board_view_model.dart';
import '../view_models/notice_form_view_model.dart';
import 'notice_date_sheet.dart';
import 'notice_labels.dart';
import 'notice_scaffold.dart';
import 'notice_toggle_row.dart';

/// 공지 추가와 수정 화면. noticeId가 없으면 새 공지를 만든다.
class NoticeFormScreen extends ConsumerWidget {
  const NoticeFormScreen({super.key, this.noticeId, this.recommended = ''});

  final String? noticeId;

  /// 월별 리포트에서 넘긴 추천 문구. 저장하기 전에는 목록에 넣지 않는다.
  final String recommended;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final board = ref.watch(noticeBoardViewModelProvider);
    if (board.hasValue) {
      return _NoticeForm(args: (id: noticeId, recommended: recommended));
    }
    return NoticeScaffold(
      title: noticeId == null ? '공지 추가' : '공지 수정',
      onBack: () => leaveNotice(context, fallback: '/notices'),
      body: board.hasError && !board.isLoading
          ? NoticeMessage(
              message: '공지를 불러오지 못했어요',
              onRetry: () => ref.invalidate(noticeBoardViewModelProvider),
            )
          : const NoticeLoading(),
    );
  }
}

class _NoticeForm extends ConsumerStatefulWidget {
  const _NoticeForm({required this.args});
  final NoticeFormArgs args;

  @override
  ConsumerState<_NoticeForm> createState() => _NoticeFormState();
}

class _NoticeFormState extends ConsumerState<_NoticeForm> {
  late final _provider = noticeFormViewModelProvider(widget.args);
  late final _content = TextEditingController(
    text: ref.read(_provider).content,
  );
  bool _isPickingDate = false;

  bool get _isNew => widget.args.id == null;

  @override
  void dispose() {
    _content.dispose();
    super.dispose();
  }

  void _leave() => leaveNotice(context, fallback: '/notices');

  Future<bool> _confirm({
    required String title,
    required String description,
    required String confirmLabel,
    required String cancelLabel,
    bool destructive = false,
  }) async {
    FocusScope.of(context).unfocus();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => ReplyDialog(
        title: title,
        description: description,
        confirmLabel: confirmLabel,
        cancelLabel: cancelLabel,
        destructive: destructive,
        onConfirm: () => Navigator.pop(context, true),
        onCancel: () => Navigator.pop(context, false),
      ),
    );
    return confirmed ?? false;
  }

  Future<void> _back() async {
    final state = ref.read(_provider);
    if (state.isSaving) return;
    if (state.isDirty &&
        !await _confirm(
          title: '저장하지 않고 나갈까요?',
          description: '바꾼 내용은 저장되지 않아요',
          confirmLabel: '나가기',
          cancelLabel: '계속 수정하기',
        )) {
      return;
    }
    if (mounted) _leave();
  }

  Future<void> _delete() async {
    // 아직 저장하지 않은 공지는 지울 것이 없어 나가기와 같다.
    if (_isNew) return _back();
    if (!await _confirm(
      title: '공지를 삭제할까요?',
      description: '삭제한 공지는 되돌릴 수 없어요',
      confirmLabel: '삭제하기',
      cancelLabel: '취소',
      destructive: true,
    )) {
      return;
    }
    if (!mounted) return;
    if (await ref.read(_provider.notifier).delete() && mounted) _leave();
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    if (await ref.read(_provider.notifier).save() && mounted) _leave();
  }

  Future<void> _pickDate() async {
    if (_isPickingDate) return;
    FocusScope.of(context).unfocus();
    setState(() => _isPickingDate = true);
    ref.read(_provider.notifier).refreshToday();
    final state = ref.read(_provider);
    final date = await showNoticeDateSheet(
      context,
      today: state.today,
      selected: state.endDate,
    );
    if (!mounted) return;
    if (date != null) ref.read(_provider.notifier).selectEndDate(date);
    setState(() => _isPickingDate = false);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(_provider);
    final viewModel = ref.read(_provider.notifier);
    return PopScope(
      canPop: !state.isDirty && !state.isSaving,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: NoticeScaffold(
        title: _isNew ? '공지 추가' : '공지 수정',
        onBack: _back,
        bottom: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          spacing: ReplySpacing.s8,
          children: [
            if (state.saveFailed)
              const _ErrorText(
                '저장하지 못했어요. 잠시 후 다시 시도해 주세요',
                textAlign: TextAlign.center,
              ),
            ReplyButton.primary(
              label: '변경 사항 저장',
              onPressed: state.canSave ? _save : null,
            ),
          ],
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            ReplySpacing.s20,
            ReplySpacing.s12,
            ReplySpacing.s20,
            ReplySpacing.s24,
          ),
          // 저장하는 동안 입력을 막아 화면의 값과 저장하는 값이 달라지지 않게 한다.
          child: AbsorbPointer(
            absorbing: state.isSaving,
            child: ExcludeFocus(
              excluding: state.isSaving,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: ReplySpacing.s24,
                children: [
                  NoticeToggleRow(
                    title: '맨 위에 고정하기',
                    description: '고정하면 끝나는 날 없이 계속 들어가요',
                    value: state.isPinned,
                    onChanged: viewModel.changePinned,
                  ),
                  _Section(
                    label: '공지 내용',
                    child: ReplyInputField(
                      controller: _content,
                      placeholder: '답글 끝에 넣을 내용을 적어 주세요',
                      maxLength: noticeMaxLength,
                      maxLines: null,
                      onChanged: viewModel.changeContent,
                    ),
                  ),
                  if (!state.isPinned)
                    _Section(
                      label: '끝나는 날',
                      error: state.isEndDatePast
                          ? '오늘이나 그 뒤의 날짜를 골라 주세요'
                          : null,
                      child: _DateField(
                        date: state.endDate,
                        isActive: _isPickingDate,
                        onPressed: _pickDate,
                      ),
                    ),
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 44),
                      child: ReplyButton.text(
                        label: '공지 삭제하기',
                        onPressed: state.isSaving ? null : _delete,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.label, required this.child, this.error});
  final String label;
  final Widget child;
  final String? error;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: ReplySpacing.s8,
    children: [
      Text(
        label,
        style: ReplyTextStyles.bodySBold.copyWith(color: ReplyColors.gray800),
      ),
      child,
      if (error case final error?) _ErrorText(error),
    ],
  );
}

class _ErrorText extends StatelessWidget {
  const _ErrorText(this.message, {this.textAlign});
  final String message;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: Text(
      message,
      textAlign: textAlign,
      style: ReplyTextStyles.caption.copyWith(color: ReplyColors.error),
    ),
  );
}

/// 날짜 입력칸 (13:14949). 시트가 열려 있는 동안 보라 테두리를 보여 준다.
class _DateField extends StatelessWidget {
  const _DateField({
    required this.date,
    required this.isActive,
    required this.onPressed,
  });

  static const _minHeight = 52.0;

  final DateTime? date;
  final bool isActive;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final date = this.date;
    return Semantics(
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onPressed,
        child: Container(
          constraints: const BoxConstraints(minHeight: _minHeight),
          padding: const EdgeInsets.fromLTRB(
            ReplySpacing.s16,
            ReplySpacing.s10,
            ReplySpacing.s12,
            ReplySpacing.s10,
          ),
          alignment: Alignment.centerLeft,
          decoration: BoxDecoration(
            color: ReplyColors.white,
            borderRadius: ReplyRadius.r14,
            border: Border.all(
              color: isActive ? ReplyColors.main500 : ReplyColors.gray200,
              width: isActive ? 1.5 : 1,
            ),
          ),
          child: Text(
            date == null ? '날짜를 선택해 주세요' : noticeFullDate(date),
            style: ReplyTextStyles.bodyM.copyWith(
              color: date == null ? ReplyColors.gray400 : ReplyColors.black,
            ),
          ),
        ),
      ),
    );
  }
}
