import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../domain/models/phrase_category.dart';
import '../../core/reply_icon.dart';
import '../../core/reply_keyboard.dart';
import '../../core/reply_navigation.dart';
import '../../core/reply_tokens.dart';
import '../../history/widgets/reply_history_widgets.dart';
import '../../store/views/notice_scaffold.dart';
import '../view_models/phrase_categories_view_model.dart';
import 'phrase_card.dart';

/// 기본 문구 관리 (28:9635).
class PhraseCategoryListScreen extends ConsumerStatefulWidget {
  const PhraseCategoryListScreen({
    super.key,
    required this.accountId,
    required this.onBack,
  });

  final String accountId;
  final VoidCallback onBack;

  @override
  ConsumerState<PhraseCategoryListScreen> createState() =>
      _PhraseCategoryListScreenState();
}

class _PhraseCategoryListScreenState
    extends ConsumerState<PhraseCategoryListScreen> {
  // 피그마에서 토스트는 화면 아래에서 58 떨어져 있다 (53:34034).
  static const _toastInset = 10.0;

  late final _provider = phraseCategoriesViewModelProvider(widget.accountId);
  Timer? _returning;

  @override
  void dispose() {
    _returning?.cancel();
    super.dispose();
  }

  void _toast(String message) =>
      showReplyToast(context, message, bottomInset: _toastInset);

  /// 저장이나 삭제 버튼을 두 번 누르면 닫히는 화면 아래의 줄이 눌리므로 잠시 막는다.
  Future<void> _open(String location) async {
    if (_returning?.isActive ?? false) return;
    await context.push(location);
    if (mounted) _returning = Timer(kDoubleTapTimeout, () {});
  }

  void _add(int count) {
    if (count >= phraseCategoryMaxCount) {
      _toast('카테고리는 $phraseCategoryMaxCount개까지 만들 수 있어요');
    } else {
      _open('/my/phrases/new');
    }
  }

  Future<void> _move(int oldIndex, int newIndex) async {
    if (oldIndex == newIndex) return;
    final done = await ref.read(_provider.notifier).move(oldIndex, newIndex);
    if (done == true || !mounted) return;
    _toast(
      done == null ? '저장하는 중이에요. 잠시 후 다시 시도해 주세요' : '바꾸지 못했어요. 잠시 후 다시 시도해 주세요',
    );
  }

  @override
  Widget build(BuildContext context) {
    final categories = ref.watch(_provider);
    final count = categories.value?.length;
    return NoticeScaffold(
      title: '기본 문구 관리',
      onBack: widget.onBack,
      trailing: count == null
          ? null
          : ReplyBarButton(ReplyGlyph.plus, '카테고리 추가', () => _add(count)),
      body: switch (categories) {
        AsyncValue(:final value?) => CustomScrollView(
          slivers: [
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                ReplySpacing.s20,
                ReplySpacing.s16,
                ReplySpacing.s20,
                formBottomInset(context),
              ),
              sliver: PhraseCard(
                itemCount: value.length,
                onReorder: _move,
                itemBuilder: (_, index) => _CategoryRow(
                  key: ValueKey(value[index].id),
                  index: index,
                  category: value[index],
                  showDivider: index < value.length - 1,
                  onTap: () => _open(
                    '/my/phrases/${Uri.encodeComponent(value[index].id)}',
                  ),
                ),
              ),
            ),
          ],
        ),
        AsyncError(isLoading: false) => NoticeMessage(
          message: '기본 문구를 불러오지 못했어요',
          onAction: () => ref.invalidate(_provider),
        ),
        _ => const NoticeLoading(),
      },
    );
  }
}

class _CategoryRow extends StatelessWidget {
  const _CategoryRow({
    super.key,
    required this.index,
    required this.category,
    required this.showDivider,
    required this.onTap,
  });

  final int index;
  final PhraseCategory category;
  final bool showDivider;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => PhraseCardRow(
    showDivider: showDivider,
    child: Row(
      children: [
        PhraseDragHandle(
          index: index,
          padding: const EdgeInsets.fromLTRB(
            ReplySpacing.s16,
            ReplySpacing.s16,
            ReplySpacing.s10,
            ReplySpacing.s16,
          ),
        ),
        Expanded(
          child: Semantics(
            button: true,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  0,
                  ReplySpacing.s16,
                  ReplySpacing.s18,
                  ReplySpacing.s16,
                ),
                child: Row(
                  spacing: ReplySpacing.s10,
                  children: [
                    Expanded(
                      child: Text(
                        category.name,
                        style: ReplyTextStyles.bodyMMedium.copyWith(
                          color: ReplyColors.black,
                        ),
                      ),
                    ),
                    Text(
                      '${category.phrases.length}개',
                      style: ReplyTextStyles.bodySMedium.copyWith(
                        color: ReplyColors.gray400,
                      ),
                    ),
                    const ReplyIcon(
                      ReplyGlyph.chevron,
                      color: Color(0xFFC4C4C7),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}
