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
import 'notice_delete_dialog.dart';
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
    if (_returning?.isActive ?? false) return;
    await _waitFor(context.push(location));
  }

  /// 저장이나 삭제 버튼을 두 번 누르면 닫히는 화면 아래의 버튼과 줄이 눌리므로 잠시 막는다.
  Future<T> _waitFor<T>(Future<T> route) async {
    final result = await route;
    if (mounted) _returning = Timer(kDoubleTapTimeout, () {});
    return result;
  }

  @override
  Widget build(BuildContext context) {
    final board = ref.watch(noticeBoardViewModelProvider);
    final isFull = board.value?.isFull ?? false;
    return NoticeScaffold(
      title: '가게 공지',
      onBack: () => leaveNotice(context),
      bottom: board.hasValue
          ? ReplyButton.primary(
              label: isFull ? noticeFullMessage : '+ 공지 추가하기',
              onPressed: isFull ? null : () => _open('/notices/new'),
            )
          : null,
      body: switch (board) {
        AsyncValue(:final value?) => _NoticeList(
          board: value,
          today: ref.watch(todayProvider),
          viewModel: ref.read(noticeBoardViewModelProvider.notifier),
          onOpen: _open,
          confirmDelete: () => _waitFor(confirmNoticeDeletion(context)),
        ),
        AsyncError(isLoading: false) => NoticeMessage(
          message: '공지를 불러오지 못했어요',
          onAction: () => ref.invalidate(noticeBoardViewModelProvider),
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
    required this.confirmDelete,
  });

  final NoticeBoard board;
  final DateTime today;
  final NoticeBoardViewModel viewModel;
  final ValueChanged<String> onOpen;
  final Future<bool> Function() confirmDelete;

  @override
  State<_NoticeList> createState() => _NoticeListState();
}

class _NoticeListState extends State<_NoticeList> {
  static const _corner = Radius.circular(18);
  static const _offOpacity = 0.45;

  int? _swipedId;

  // 지운 공지의 번호를 새 공지가 다시 쓸 수 있어 밀어 둔 상태를 남기지 않는다.
  @override
  void didUpdateWidget(_NoticeList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.board.notices.any((notice) => notice.id == _swipedId)) {
      _swipedId = null;
    }
  }

  Future<void> _apply(Future<bool?> change) async {
    final done = await change;
    if (done == true || !mounted) return;
    showReplyToast(
      context,
      done == null ? '저장하는 중이에요. 잠시 후 다시 시도해 주세요' : '바꾸지 못했어요. 잠시 후 다시 시도해 주세요',
      aboveButton: true,
    );
  }

  Future<void> _delete(int id) async {
    if (!await widget.confirmDelete() || !mounted) return;
    await _apply(widget.viewModel.remove(id));
  }

  /// 공지 넣기를 끄면 목록을 흐리게 한다 (884:19348). 흐려도 고칠 수 있다.
  Widget _dimmed({Key? key, required Widget child}) => Opacity(
    key: key,
    opacity: widget.board.isEnabled ? 1 : _offOpacity,
    child: child,
  );

  Widget _row(List<StoreNotice> notices, int index) {
    final notice = notices[index];
    final isLast = index == notices.length - 1;
    return _dimmed(
      key: ValueKey(notice.id),
      child: ClipRRect(
        borderRadius: BorderRadius.vertical(
          top: index == 0 ? _corner : Radius.zero,
          bottom: isLast ? _corner : Radius.zero,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            NoticeEditRow(
              index: index,
              notice: notice,
              today: widget.today,
              isSwiped: _swipedId == notice.id,
              onTap: () => widget.onOpen('/notices/${notice.id}'),
              onSwiped: (swiped) =>
                  setState(() => _swipedId = swiped ? notice.id : null),
              onDelete: () => _delete(notice.id),
            ),
            if (!isLast)
              const Divider(
                height: 1,
                thickness: 1,
                color: ReplyColors.gray100,
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final NoticeBoard(:isEnabled, :modifiedAt) = widget.board;
    final notices = widget.board.orderedOn(widget.today);
    final movableCount = notices
        .where((notice) => notice.statusOn(widget.today) != NoticeStatus.ended)
        .length;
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
            description: '관련 있는 공지가\nAI 답글 끝에 들어가요',
            value: isEnabled,
            onChanged: (value) => _apply(widget.viewModel.setEnabled(value)),
          ),
          const SizedBox(height: ReplySpacing.s24),
          _dimmed(
            child: Padding(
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
                      '공지 ${notices.length}/$noticeMaxCount',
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
          ),
          if (notices.isEmpty)
            _dimmed(
              child: const NoticeEmptyCard(
                title: '아직 등록한 공지가 없어요',
                description: '휴무나 이벤트처럼 답글에 넣을 내용을 적어 두세요',
              ),
            ),
        ],
      ),
      itemCount: movableCount,
      itemBuilder: (_, index) => _row(notices, index),
      // 끝난 공지는 순서를 바꿀 수 없어 옮기는 목록 밖에 둔다.
      footer: Column(
        children: [
          for (var i = movableCount; i < notices.length; i++) _row(notices, i),
        ],
      ),
    );
  }
}
