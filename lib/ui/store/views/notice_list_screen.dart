import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../data/clock.dart';
import '../../../domain/models/store_notice.dart';
import '../../core/reply_buttons.dart';
import '../../core/reply_tokens.dart';
import '../../history/widgets/reply_history_widgets.dart';
import '../view_models/notice_board_view_model.dart';
import 'notice_edit_row.dart';
import 'notice_empty_card.dart';
import 'notice_labels.dart';
import 'notice_scaffold.dart';
import 'notice_toggle_row.dart';

class NoticeListScreen extends ConsumerStatefulWidget {
  const NoticeListScreen({super.key});

  @override
  ConsumerState<NoticeListScreen> createState() => _NoticeListScreenState();
}

class _NoticeListScreenState extends ConsumerState<NoticeListScreen> {
  Timer? _returning;

  @override
  void dispose() {
    _returning?.cancel();
    super.dispose();
  }

  Future<void> _open(String location) async {
    // 저장 버튼을 두 번 누르면 닫히는 화면 아래의 추가 버튼이 눌리므로 잠시 막는다.
    if (_returning?.isActive ?? false) return;
    await context.push(location);
    if (mounted) _returning = Timer(kDoubleTapTimeout, () {});
  }

  @override
  Widget build(BuildContext context) {
    final board = ref.watch(noticeBoardViewModelProvider);
    return NoticeScaffold(
      title: '가게 공지',
      onBack: () => leaveNotice(context),
      bottom: board.hasValue
          ? ReplyButton.primary(
              label: '+ 공지 추가하기',
              onPressed: () => _open('/notices/new'),
            )
          : null,
      body: switch (board) {
        AsyncValue(:final value?) => _NoticeList(
          board: value,
          today: ref.watch(todayProvider),
          viewModel: ref.read(noticeBoardViewModelProvider.notifier),
          onOpen: _open,
        ),
        AsyncError(isLoading: false) => NoticeMessage(
          message: '공지를 불러오지 못했어요',
          onRetry: () => ref.invalidate(noticeBoardViewModelProvider),
        ),
        _ => const NoticeLoading(),
      },
    );
  }
}

class _NoticeList extends StatefulWidget {
  const _NoticeList({
    required this.board,
    required this.today,
    required this.viewModel,
    required this.onOpen,
  });

  final NoticeBoard board;
  final DateTime today;
  final NoticeBoardViewModel viewModel;
  final ValueChanged<String> onOpen;

  @override
  State<_NoticeList> createState() => _NoticeListState();
}

class _NoticeListState extends State<_NoticeList> {
  static const _corner = Radius.circular(18);

  String? _swipedId;

  Future<void> _apply(Future<bool?> change) async {
    final done = await change;
    if (done == true || !mounted) return;
    showReplyToast(
      context,
      done == null ? '저장하는 중이에요. 잠시 후 다시 시도해 주세요' : '바꾸지 못했어요. 잠시 후 다시 시도해 주세요',
    );
  }

  @override
  Widget build(BuildContext context) {
    final NoticeBoard(:notices, :isEnabled, :modifiedAt) = widget.board;
    return ReorderableListView.builder(
      buildDefaultDragHandles: false,
      padding: const EdgeInsets.fromLTRB(
        ReplySpacing.s20,
        ReplySpacing.s12,
        ReplySpacing.s20,
        ReplySpacing.s24,
      ),
      onReorderStart: (_) => setState(() => _swipedId = null),
      onReorderItem: (oldIndex, newIndex) =>
          _apply(widget.viewModel.move(oldIndex, newIndex)),
      header: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          NoticeToggleRow(
            title: '답글에 공지 넣기',
            description: '새로 만드는 AI 답글 끝에\n공지 내용이 함께 반영돼요',
            value: isEnabled,
            onChanged: (value) => _apply(widget.viewModel.setEnabled(value)),
          ),
          const SizedBox(height: ReplySpacing.s24),
          if (notices.isEmpty)
            const NoticeEmptyCard(
              title: '아직 등록한 공지가 없어요',
              description: '휴무나 이벤트처럼 답글에 함께 넣을 내용을 적어 두세요',
            )
          else
            Padding(
              padding: const EdgeInsets.fromLTRB(
                ReplySpacing.s4,
                0,
                ReplySpacing.s4,
                ReplySpacing.s10,
              ),
              child: Row(
                spacing: ReplySpacing.s8,
                children: [
                  Expanded(
                    child: Text(
                      '공지 ${notices.length}개',
                      style: ReplyTextStyles.bodyMBold.copyWith(
                        color: ReplyColors.black,
                      ),
                    ),
                  ),
                  if (modifiedAt != null)
                    Expanded(
                      child: Text(
                        '마지막 수정 ${noticeShortDate(modifiedAt, widget.today)}',
                        textAlign: TextAlign.end,
                        style: ReplyTextStyles.caption.copyWith(
                          color: ReplyColors.gray400,
                        ),
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
      itemCount: notices.length,
      itemBuilder: (context, index) {
        final notice = notices[index];
        final isLast = index == notices.length - 1;
        return ClipRRect(
          key: ValueKey(notice.id),
          borderRadius: BorderRadius.vertical(
            top: index == 0 ? _corner : Radius.zero,
            bottom: isLast ? _corner : Radius.zero,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              NoticeEditRow(
                index: index,
                content: notice.content,
                period: noticePeriod(notice, widget.today),
                isPinned: notice.isPinned,
                isSwiped: _swipedId == notice.id,
                onTap: () => widget.onOpen('/notices/${notice.id}'),
                onSwiped: (swiped) =>
                    setState(() => _swipedId = swiped ? notice.id : null),
                onDelete: () => _apply(widget.viewModel.remove(notice.id)),
              ),
              if (!isLast)
                const Divider(
                  height: 1,
                  thickness: 1,
                  color: ReplyColors.gray100,
                ),
            ],
          ),
        );
      },
    );
  }
}
