import 'dart:async';
import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../domain/models/phrase_category.dart';
import '../../core/reply_buttons.dart';
import '../../core/reply_feedback.dart';
import '../../core/reply_icon.dart';
import '../../core/reply_inputs.dart';
import '../../core/reply_tokens.dart';
import '../../history/widgets/reply_history_widgets.dart';
import '../../store/views/notice_scaffold.dart';
import '../../store/views/store_form_scaffold.dart';
import '../view_models/phrase_categories_view_model.dart';
import '../view_models/phrase_category_form_view_model.dart';
import 'phrase_card.dart';

/// 카테고리 추가(28:9904)와 수정(28:9698). categoryId가 없으면 새 카테고리를 만든다.
class PhraseCategoryFormScreen extends ConsumerWidget {
  const PhraseCategoryFormScreen({
    super.key,
    this.categoryId,
    required this.onClose,
  });

  final String? categoryId;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categories = ref.watch(phraseCategoriesViewModelProvider);
    if (categories.hasValue) {
      return _PhraseCategoryForm(categoryId: categoryId, onClose: onClose);
    }
    return NoticeScaffold(
      title: categoryId == null ? '카테고리 추가' : '카테고리 수정',
      onBack: onClose,
      body: categories.hasError && !categories.isLoading
          ? NoticeMessage(
              message: '기본 문구를 불러오지 못했어요',
              onAction: () => ref.invalidate(phraseCategoriesViewModelProvider),
            )
          : const NoticeLoading(),
    );
  }
}

/// 열려 있는 문구 입력칸. phraseId가 null이면 새 문구다.
typedef _PhraseEditor = ({String? phraseId, String initialText});

class _PhraseCategoryForm extends ConsumerStatefulWidget {
  const _PhraseCategoryForm({required this.categoryId, required this.onClose});
  final String? categoryId;
  final VoidCallback onClose;

  @override
  ConsumerState<_PhraseCategoryForm> createState() =>
      _PhraseCategoryFormState();
}

class _PhraseCategoryFormState extends ConsumerState<_PhraseCategoryForm> {
  late final _provider = phraseCategoryFormViewModelProvider(widget.categoryId);
  late final TextEditingController _name;
  final _nameFocus = FocusNode();
  final _phrase = TextEditingController();
  final _phraseFocus = FocusNode();
  final _editorKey = GlobalKey();

  _PhraseEditor? _editor;
  Timer? _closing;
  double? _viewportHeight;

  PhraseCategoryFormViewModel get _viewModel => ref.read(_provider.notifier);

  /// 문구 입력칸에 적었지만 아직 목록에 넣지 않은 내용이 있는지.
  bool get _hasPendingPhrase => switch (_editor) {
    final editor? => _phrase.text != editor.initialText,
    null => false,
  };

  /// 문구 입력칸의 버튼을 두 번 누르면 그 자리로 올라온 줄이나 [저장]이 눌리므로 잠시 막는다.
  bool get _isClosing => _closing?.isActive ?? false;

  @override
  void initState() {
    super.initState();
    final state = ref.read(_provider);
    _name = TextEditingController(text: state.name);
    if (state.isNew) _nameFocus.requestFocus();
  }

  @override
  void dispose() {
    _closing?.cancel();
    _name.dispose();
    _nameFocus.dispose();
    _phrase.dispose();
    _phraseFocus.dispose();
    super.dispose();
  }

  void _openEditor([Phrase? phrase]) {
    if (_isClosing) return;
    // 적던 내용을 잃지 않도록 먼저 넣거나 취소하게 한다.
    if (_hasPendingPhrase) return _focusEditor();
    final text = phrase?.text ?? '';
    setState(() => _editor = (phraseId: phrase?.id, initialText: text));
    _phrase.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focusEditor();
    });
  }

  /// 키보드가 올라와 화면이 줄어들면 입력칸과 버튼이 가려지지 않게 한다.
  bool _onMetricsChanged(ScrollMetricsNotification event) {
    // 목록을 미는 동안에도 전체 길이가 바뀌며 알림이 오므로 화면 높이가 바뀐 때만 따라간다.
    if (event.depth == 0 &&
        event.metrics.viewportDimension != _viewportHeight) {
      _viewportHeight = event.metrics.viewportDimension;
      if (_phraseFocus.hasFocus) _showEditor();
    }
    return false;
  }

  /// 여러 줄을 적어 입력칸이 길어지면 아래 버튼까지 보이게 한다.
  bool _onEditorResized(SizeChangedLayoutNotification _) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _phraseFocus.hasFocus) _showEditor();
    });
    return true;
  }

  void _focusEditor() {
    _phraseFocus.requestFocus();
    _showEditor();
  }

  void _showEditor() {
    final editor = _editorKey.currentContext;
    if (editor == null) return;
    for (final policy in [
      ScrollPositionAlignmentPolicy.keepVisibleAtStart,
      // 화면보다 길면 버튼이 있는 아래쪽을 보여 준다.
      ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
    ]) {
      Scrollable.ensureVisible(editor, alignmentPolicy: policy);
    }
  }

  void _closeEditor() {
    _phraseFocus.unfocus();
    _closing = Timer(kDoubleTapTimeout, () {});
    setState(() => _editor = null);
    _phrase.clear();
  }

  void _submitPhrase(String text) {
    final editor = _editor;
    if (editor == null) return;
    final done = switch (editor.phraseId) {
      final id? => _viewModel.updatePhrase(id, text),
      null => _viewModel.addPhrase(text),
    };
    if (done) _closeEditor();
  }

  void _removePhrase() {
    final id = _editor?.phraseId;
    if (id != null && _viewModel.removePhrase(id)) _closeEditor();
  }

  Future<void> _save() async {
    if (_isClosing) return;
    FocusScope.of(context).unfocus();
    if (await _viewModel.save() && mounted) widget.onClose();
  }

  Future<void> _back() async {
    final state = ref.read(_provider);
    if (state.isSaving) return;
    if (state.isDirty || _hasPendingPhrase) {
      final leave = await _confirm(
        title: '저장하지 않고 나갈까요?',
        description: '바꾼 내용은 저장되지 않아요',
        confirmLabel: '나가기',
        cancelLabel: '계속 수정하기',
      );
      if (!leave) return;
    }
    if (mounted) widget.onClose();
  }

  Future<void> _delete() async {
    final state = ref.read(_provider);
    final saved = state.saved;
    if (saved == null || state.isSaving) return;
    if (!_viewModel.canDelete) {
      _toast('카테고리는 최소 $phraseCategoryMinCount개 남겨야 해요');
      return;
    }
    // 저장하지 않은 추가·삭제도 함께 사라지므로 화면에 보이는 문구를 센다.
    final count = state.phrases.length;
    final confirmed = await _confirm(
      title: "'${saved.name}' 카테고리를\n삭제할까요?",
      description: count == 0
          ? '삭제하면 되돌릴 수 없어요'
          : '안에 있는 문구 $count개도 함께 지워지고\n되돌릴 수 없어요',
      confirmLabel: '삭제하기',
      cancelLabel: '취소',
    );
    if (!confirmed || !mounted) return;
    final deleted = await _viewModel.delete();
    if (!mounted) return;
    if (deleted) {
      widget.onClose();
    } else {
      _toast('삭제하지 못했어요. 다시 시도해 주세요');
    }
  }

  Future<bool> _confirm({
    required String title,
    required String description,
    required String confirmLabel,
    required String cancelLabel,
  }) async {
    FocusScope.of(context).unfocus();
    final confirmed = await showDialog<bool>(
      context: context,
      barrierColor: const Color(0x73000000),
      useSafeArea: false,
      builder: (context) {
        // 상태바와 홈 표시줄 높이가 달라도 화면 한가운데에 둔다.
        final padding = MediaQuery.paddingOf(context);
        return SafeArea(
          minimum: EdgeInsets.symmetric(
            vertical: max(padding.top, padding.bottom),
          ),
          child: ReplyDialog(
            title: title,
            description: description,
            confirmLabel: confirmLabel,
            cancelLabel: cancelLabel,
            onConfirm: () => Navigator.pop(context, true),
            onCancel: () => Navigator.pop(context, false),
          ),
        );
      },
    );
    return confirmed ?? false;
  }

  void _toast(String message) =>
      showReplyToast(context, message, aboveButton: true);

  Widget _phraseEditor() {
    const placeholder = '문구를 입력하세요';
    return Padding(
      key: _editorKey,
      // 공통 입력 줄의 위아래 여백 12에 더해 카드 안쪽 여백을 맞춘다.
      padding: const EdgeInsets.symmetric(
        horizontal: ReplySpacing.s16,
        vertical: ReplySpacing.s2,
      ),
      child: SizeChangedLayoutNotifier(
        child: _editor?.phraseId == null
            ? ReplyPhraseRow.create(
                controller: _phrase,
                focusNode: _phraseFocus,
                placeholder: placeholder,
                maxLength: phraseMaxLength,
                onCancel: _closeEditor,
                onAdd: _submitPhrase,
              )
            : ReplyPhraseRow.edit(
                controller: _phrase,
                focusNode: _phraseFocus,
                placeholder: placeholder,
                maxLength: phraseMaxLength,
                onDelete: _removePhrase,
                onCancel: _closeEditor,
                onSave: _submitPhrase,
              ),
      ),
    );
  }

  Widget _content(PhraseCategoryFormState state) {
    final editor = _editor;
    final phrases = state.phrases;
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(
            ReplySpacing.s20,
            ReplySpacing.s16,
            ReplySpacing.s20,
            0,
          ),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: ReplySpacing.s10,
              children: [
                const _Label('카테고리 이름'),
                ReplyInputField(
                  controller: _name,
                  focusNode: _nameFocus,
                  placeholder: '카테고리 이름을 입력하세요',
                  maxLength: phraseCategoryNameMaxLength,
                  inlineCounter: true,
                  onChanged: _viewModel.changeName,
                ),
                const SizedBox(height: ReplySpacing.s14),
                _Label('문구 ${phrases.length}/$phraseMaxCount'),
              ],
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(
            ReplySpacing.s20,
            ReplySpacing.s10,
            ReplySpacing.s20,
            ReplySpacing.s24,
          ),
          sliver: PhraseCard(
            itemCount: phrases.length,
            onReorder: _viewModel.movePhrase,
            itemBuilder: (_, index) {
              final phrase = phrases[index];
              return PhraseCardRow(
                key: ValueKey(phrase.id),
                showDivider: true,
                child: editor?.phraseId == phrase.id
                    ? _phraseEditor()
                    : _PhraseListRow(
                        index: index,
                        text: phrase.text,
                        onTap: () => _openEditor(phrase),
                      ),
              );
            },
            footer: editor != null && editor.phraseId == null
                ? _phraseEditor()
                : _AddRow(onTap: state.isFull ? null : _openEditor),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(_provider);
    return ListenableBuilder(
      listenable: _phrase,
      builder: (context, child) => PopScope(
        canPop: !state.isDirty && !state.isSaving && !_hasPendingPhrase,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _back();
        },
        child: child!,
      ),
      child: NoticeScaffold(
        title: state.isNew ? '카테고리 추가' : '카테고리 수정',
        onBack: _back,
        trailing: state.isNew ? null : _DeleteButton(onPressed: _delete),
        // 문구를 적는 동안에는 [추가]와 헷갈리지 않게 숨긴다 (28:9755).
        bottom: _editor != null
            ? null
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                spacing: ReplySpacing.s8,
                children: [
                  if (state.saveFailed)
                    const StoreErrorText(
                      '저장하지 못했어요. 잠시 후 다시 시도해 주세요',
                      textAlign: TextAlign.center,
                    ),
                  ReplyButton.primary(
                    label: '저장',
                    onPressed: state.canSave ? _save : null,
                  ),
                ],
              ),
        body: StoreFormLock(
          locked: state.isSaving,
          child: NotificationListener<ScrollMetricsNotification>(
            onNotification: _onMetricsChanged,
            child: NotificationListener<SizeChangedLayoutNotification>(
              onNotification: _onEditorResized,
              child: _content(state),
            ),
          ),
        ),
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: ReplyTextStyles.bodySMedium.copyWith(color: ReplyColors.gray600),
  );
}

class _DeleteButton extends StatelessWidget {
  const _DeleteButton({required this.onPressed});
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: onPressed,
    style: TextButton.styleFrom(
      minimumSize: const Size.square(44),
      padding: const EdgeInsets.only(right: ReplySpacing.s10),
      alignment: Alignment.centerRight,
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      foregroundColor: ReplyColors.error,
      textStyle: ReplyTextStyles.bodyMMedium,
    ),
    child: const Text('삭제'),
  );
}

class _PhraseListRow extends StatelessWidget {
  const _PhraseListRow({
    required this.index,
    required this.text,
    required this.onTap,
  });

  final int index;
  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Semantics(
          button: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(
                ReplySpacing.s20,
                ReplySpacing.s14,
                0,
                ReplySpacing.s14,
              ),
              child: Text(
                text,
                style: ReplyTextStyles.bodyM.copyWith(color: ReplyColors.black),
              ),
            ),
          ),
        ),
      ),
      PhraseDragHandle(
        index: index,
        padding: const EdgeInsets.fromLTRB(
          ReplySpacing.s12,
          ReplySpacing.s14,
          ReplySpacing.s16,
          ReplySpacing.s14,
        ),
      ),
    ],
  );
}

class _AddRow extends StatelessWidget {
  const _AddRow({required this.onTap});

  /// 문구가 가득 차면 null이고, 누를 수 없다.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final color = onTap == null ? ReplyColors.gray400 : ReplyColors.main500;
    return Semantics(
      button: true,
      enabled: onTap != null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: ReplySpacing.s20,
            vertical: ReplySpacing.s16,
          ),
          child: Row(
            spacing: ReplySpacing.s8,
            children: [
              ReplyIcon(ReplyGlyph.plus, size: 20, color: color),
              Expanded(
                child: Text(
                  '문구 추가',
                  style: ReplyTextStyles.bodyMMedium.copyWith(color: color),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
