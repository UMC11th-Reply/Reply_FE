import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../domain/models/store_notice.dart';
import '../../core/reply_buttons.dart';
import '../../core/reply_feedback.dart';
import '../../core/reply_inputs.dart';
import '../../core/reply_tokens.dart';
import '../../history/widgets/reply_history_widgets.dart';
import '../view_models/notice_board_view_model.dart';
import '../view_models/notice_form_view_model.dart';
import 'notice_date_sheet.dart';
import 'notice_delete_dialog.dart';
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
              onAction: () => ref.invalidate(noticeBoardViewModelProvider),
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
  late final TextEditingController _content;

  /// 열려 있는 날짜 시트를 부른 입력칸.
  NoticeDateEdge? _pickingEdge;

  Timer? _returning;

  /// 공지가 가득 차 새 공지를 쓸 수 없는지.
  /// 열 때 한 번만 확인해, 마지막 한 자리를 채운 뒤 닫히는 동안 안내로 바뀌지 않게 한다.
  late final bool _isBlocked;

  bool get _isNew => widget.args.id == null;

  @override
  void initState() {
    super.initState();
    _content = TextEditingController(text: ref.read(_provider).content);
    _isBlocked =
        _isNew &&
        (ref.read(noticeBoardViewModelProvider).value?.isFull ?? false);
  }

  @override
  void dispose() {
    _returning?.cancel();
    _content.dispose();
    super.dispose();
  }

  void _leave() => leaveNotice(context, fallback: '/notices');

  Future<bool> _confirmLeave() async {
    FocusScope.of(context).unfocus();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => ReplyDialog(
        title: '저장하지 않고 나갈까요?',
        description: '바꾼 내용은 저장되지 않아요',
        confirmLabel: '나가기',
        cancelLabel: '계속 수정하기',
        onConfirm: () => Navigator.pop(context, true),
        onCancel: () => Navigator.pop(context, false),
      ),
    );
    return confirmed ?? false;
  }

  Future<void> _back() async {
    final state = ref.read(_provider);
    if (state.isSaving) return;
    if (state.isDirty && !await _confirmLeave()) return;
    if (mounted) _leave();
  }

  Future<void> _delete() async {
    FocusScope.of(context).unfocus();
    if (!await confirmNoticeDeletion(context)) return;
    if (!mounted) return;
    if (await ref.read(_provider.notifier).delete() && mounted) _leave();
  }

  Future<void> _save() async {
    // 날짜 시트의 [선택 완료]를 두 번 누르면 아래의 저장 버튼이 눌리므로 잠시 막는다.
    if (_returning?.isActive ?? false) return;
    FocusScope.of(context).unfocus();
    final viewModel = ref.read(_provider.notifier);
    if (!viewModel.checkInsertion()) return _showEveryReplyLimit();
    if (await viewModel.save() && mounted) _leave();
  }

  void _changePinned(bool isPinned) {
    if (ref.read(_provider.notifier).changePinned(isPinned)) return;
    showReplyToast(
      context,
      '고정은 최대 $pinnedNoticeMaxCount개까지 할 수 있어요.\n다른 고정을 먼저 풀어 주세요',
    );
  }

  void _changeInsertion(NoticeInsertion insertion) {
    if (!ref.read(_provider.notifier).changeInsertion(insertion)) {
      _showEveryReplyLimit();
    }
  }

  void _showEveryReplyLimit() =>
      showReplyToast(context, "'모든 답글에'는 1개만 설정할 수 있어요.\n다른 공지의 설정을 먼저 바꿔 주세요");

  Future<void> _pickDate(NoticeDateEdge edge) async {
    if (_pickingEdge != null) return;
    FocusScope.of(context).unfocus();
    setState(() => _pickingEdge = edge);
    ref.read(_provider.notifier).refreshToday();
    final state = ref.read(_provider);
    // 끝난 공지는 지난 기간을 지우고 새로 고르게 한다.
    final isPast = state.isEndedPeriod;
    // 고른 기간이 등록하기 전에 지나갔으면 오늘부터 시작해 끝나는 날만 고르면 되게 한다.
    final startsToday = !isPast && !state.canStartOnDate;
    final period = await showNoticeDateSheet(
      context,
      today: state.today,
      edge: isPast ? NoticeDateEdge.start : edge,
      start: switch ((isPast, startsToday)) {
        (true, _) => null,
        (_, true) => state.today,
        _ => state.startDate,
      },
      end: isPast || startsToday ? null : state.endDate,
    );
    if (!mounted) return;
    _returning = Timer(kDoubleTapTimeout, () {});
    if (period != null) ref.read(_provider.notifier).selectPeriod(period);
    setState(() => _pickingEdge = null);
  }

  @override
  Widget build(BuildContext context) {
    if (_isBlocked) {
      return NoticeScaffold(
        title: '공지 추가',
        onBack: _leave,
        body: NoticeMessage(
          message: noticeFullMessage,
          actionLabel: '공지 목록 보기',
          onAction: () => context.pushReplacement('/notices'),
        ),
      );
    }
    final state = ref.watch(_provider);
    final viewModel = ref.read(_provider.notifier);
    return PopScope(
      canPop: !state.isDirty && !state.isSaving,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: NoticeScaffold(
        title: switch (state.wasEnded) {
          true => '끝난 공지',
          false => _isNew ? '공지 추가' : '공지 수정',
        },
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
              label: switch (state.wasEnded) {
                true => '다시 등록하기',
                false => _isNew ? '등록하기' : '변경 사항 저장',
              },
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
                  if (state.wasEnded) const _EndedBanner(),
                  NoticeToggleRow(
                    title: '맨 위에 고정하기',
                    description: '고정하면 끝나는 날 없이 계속 들어가요',
                    value: state.isPinned,
                    onChanged: _changePinned,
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
                  _Section(
                    label: '답글에 넣는 방식',
                    hint: switch (state.insertion) {
                      NoticeInsertion.whenRelated => '리뷰와 관련 있는 답글에만 들어가요',
                      NoticeInsertion.everyReply => '새로 만드는 모든 답글에 들어가요',
                    },
                    child: Wrap(
                      spacing: ReplySpacing.s8,
                      runSpacing: ReplySpacing.s8,
                      children: [
                        for (final insertion in NoticeInsertion.values)
                          ReplySelectChip(
                            label: insertion.label,
                            selected: state.insertion == insertion,
                            onSelected: (_) => _changeInsertion(insertion),
                          ),
                      ],
                    ),
                  ),
                  if (!state.isPinned)
                    _PeriodSection(
                      state: state,
                      pickingEdge: _pickingEdge,
                      onPressed: _pickDate,
                    ),
                  if (!_isNew)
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
  const _Section({
    required this.label,
    required this.child,
    this.hint,
    this.error,
  });
  final String label;
  final String? hint;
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
      if (error case final error?)
        _ErrorText(error)
      else if (hint case final hint?)
        Text(
          hint,
          style: ReplyTextStyles.caption.copyWith(color: ReplyColors.gray600),
        ),
    ],
  );
}

class _PeriodSection extends StatelessWidget {
  const _PeriodSection({
    required this.state,
    required this.pickingEdge,
    required this.onPressed,
  });

  final NoticeFormState state;
  final NoticeDateEdge? pickingEdge;
  final ValueChanged<NoticeDateEdge> onPressed;

  @override
  Widget build(BuildContext context) {
    final NoticeFormState(:startDate, :endDate, :today) = state;
    final isEnded = state.isEndedPeriod;
    return _Section(
      label: '노출 기간',
      hint: isEnded && endDate != null
          ? '${noticeDayCount(startDate, endDate)}일 동안 보였어요'
          : null,
      error: state.isEndDatePast && !isEnded ? '오늘이나 그 뒤의 날짜를 골라 주세요' : null,
      child: Row(
        spacing: ReplySpacing.s8,
        children: [
          Expanded(
            child: _DateField(
              label: '시작하는 날',
              date: startDate,
              today: today,
              isActive: pickingEdge == NoticeDateEdge.start,
              onPressed: () => onPressed(NoticeDateEdge.start),
            ),
          ),
          ExcludeSemantics(
            child: Text(
              '~',
              style: ReplyTextStyles.bodyM.copyWith(color: ReplyColors.gray600),
            ),
          ),
          Expanded(
            child: _DateField(
              label: '끝나는 날',
              date: endDate,
              today: today,
              isActive: pickingEdge == NoticeDateEdge.end,
              onPressed: () => onPressed(NoticeDateEdge.end),
            ),
          ),
        ],
      ),
    );
  }
}

/// 끝난 공지 화면의 안내 (828:16248).
class _EndedBanner extends StatelessWidget {
  const _EndedBanner();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(ReplySpacing.s16),
    decoration: const BoxDecoration(
      color: ReplyColors.gray100,
      borderRadius: ReplyRadius.r12,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: ReplySpacing.s2,
      children: [
        Text(
          '끝난 공지예요',
          style: ReplyTextStyles.bodySBold.copyWith(color: ReplyColors.black),
        ),
        Text(
          '날짜를 새로 정하면 다시 쓸 수 있어요',
          style: ReplyTextStyles.caption.copyWith(color: ReplyColors.gray600),
        ),
      ],
    ),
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
    required this.label,
    required this.date,
    required this.today,
    required this.isActive,
    required this.onPressed,
  });

  static const _minHeight = 52.0;

  final String label;
  final DateTime? date;
  final DateTime today;
  final bool isActive;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final date = this.date;
    return Semantics(
      button: true,
      label: date == null ? null : label,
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
            date == null ? label : noticeFieldDate(date, today),
            style: ReplyTextStyles.bodyM.copyWith(
              color: date == null ? ReplyColors.gray400 : ReplyColors.black,
            ),
          ),
        ),
      ),
    );
  }
}
