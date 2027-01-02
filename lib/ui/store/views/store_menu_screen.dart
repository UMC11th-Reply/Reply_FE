import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../domain/models/store_info.dart';
import '../../core/reply_icon.dart';
import '../../core/reply_inputs.dart';
import '../../core/reply_tokens.dart';
import '../../history/widgets/reply_history_widgets.dart';
import '../view_models/store_menu_view_model.dart';
import 'store_form_scaffold.dart';

class StoreMenuScreen extends ConsumerStatefulWidget {
  const StoreMenuScreen({super.key});

  @override
  ConsumerState<StoreMenuScreen> createState() => _StoreMenuScreenState();
}

class _StoreMenuScreenState extends ConsumerState<StoreMenuScreen> {
  final _input = TextEditingController();
  final _focus = FocusNode();
  String? _error;
  ScaffoldFeatureController<SnackBar, SnackBarClosedReason>? _undoToast;

  StoreMenuViewModel get _viewModel =>
      ref.read(storeMenuViewModelProvider.notifier);

  @override
  void dispose() {
    _input.dispose();
    _focus.dispose();
    super.dispose();
  }

  bool _add(String name) {
    final result = _viewModel.add(name);
    if (result == MenuAddResult.added) _input.clear();
    setState(() {
      _error = switch (result) {
        MenuAddResult.added => null,
        MenuAddResult.empty => '이름을 적어 주세요',
        MenuAddResult.tooLong => '$menuNameMaxLength자까지 쓸 수 있어요',
        MenuAddResult.duplicated => '이미 등록했어요',
        MenuAddResult.full => null,
      };
    });
    if (result == MenuAddResult.full) _showFull();
    return result == MenuAddResult.added;
  }

  void _showFull() => showReplyToast(
    context,
    '최대 $storeMenuMaxCount개까지 등록할 수 있어요.\n안 쓰는 항목을 지우고 추가해 주세요',
    aboveButton: true,
  );

  void _remove(List<String> menus, String name) {
    // 연달아 지우면 앞에서 지운 메뉴의 토스트가 뒤늦게 뜨지 않게 한다.
    _hideUndo();
    _viewModel.remove(name);
    late final ScaffoldFeatureController<SnackBar, SnackBarClosedReason> toast;
    toast = showReplyToast(
      context,
      '삭제 취소',
      aboveButton: true,
      // 사라지는 중인 앞 토스트를 누르면 지금 토스트까지 지워지지 않게 넘긴다.
      onPressed: () {
        if (_undoToast == toast) _restore(name, menus.indexOf(name));
      },
    );
    _undoToast = toast;
    toast.closed.whenComplete(() {
      if (_undoToast == toast) _undoToast = null;
    });
  }

  void _restore(String name, int index) {
    if (!mounted) return;
    _hideUndo();
    if (!_viewModel.restore(name, index)) _showFull();
  }

  void _hideUndo() {
    if (_undoToast == null) return;
    _undoToast = null;
    // 앞 토스트가 사라지는 중이면 아직 뜨지 않은 토스트까지 함께 지운다.
    ScaffoldMessenger.of(context).clearSnackBars();
  }

  Future<bool> _save() async {
    _hideUndo();
    // 입력칸에 적어 두고 추가하지 않은 메뉴도 함께 저장한다.
    if (_input.text.trim().isNotEmpty && !_add(_input.text)) return false;
    return _viewModel.save();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    onPopInvokedWithResult: (didPop, _) {
      if (didPop) _hideUndo();
    },
    child: StoreFormScaffold<List<String>>(
      title: '메뉴 및 서비스 등록',
      draft: ref.watch(storeMenuViewModelProvider),
      onRetry: () => ref.invalidate(storeMenuViewModelProvider),
      onSave: _save,
      hasPendingInput: _input.text.trim().isNotEmpty,
      builder: (context, menus) => _MenuForm(
        menus: menus,
        input: _input,
        focus: _focus,
        error: _error,
        onAdd: (name) {
          if (!_add(name)) return;
          if (menus.length + 1 >= storeMenuMaxCount) return _showFull();
          // 이어서 여러 메뉴를 적을 수 있게 키보드를 닫지 않는다.
          _focus.requestFocus();
        },
        onInputChanged: () => setState(() => _error = null),
        onFullPressed: _showFull,
        onRemove: (name) => _remove(menus, name),
      ),
    ),
  );
}

class _MenuForm extends StatelessWidget {
  const _MenuForm({
    required this.menus,
    required this.input,
    required this.focus,
    required this.error,
    required this.onAdd,
    required this.onInputChanged,
    required this.onFullPressed,
    required this.onRemove,
  });

  final List<String> menus;
  final TextEditingController input;
  final FocusNode focus;
  final String? error;
  final ValueChanged<String> onAdd;
  final VoidCallback onInputChanged;
  final VoidCallback onFullPressed;
  final ValueChanged<String> onRemove;

  @override
  Widget build(BuildContext context) {
    final isFull = menus.length >= storeMenuMaxCount;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _FullInput(
          onPressed: isFull ? onFullPressed : null,
          child: ReplyInputField.add(
            controller: input,
            focusNode: focus,
            enabled: !isFull,
            placeholder: isFull ? '더 추가할 수 없어요' : '예) 딸기 라떼',
            maxLength: menuNameMaxLength,
            onConfirm: onAdd,
            onChanged: (_) => onInputChanged(),
          ),
        ),
        if (error case final error?) ...[
          const SizedBox(height: ReplySpacing.s8),
          StoreErrorText(error),
        ],
        const SizedBox(height: ReplySpacing.s24),
        Row(
          spacing: ReplySpacing.s8,
          children: [
            Expanded(
              child: Text(
                '등록한 메뉴 및 서비스',
                style: ReplyTextStyles.bodySBold.copyWith(
                  color: ReplyColors.gray800,
                ),
              ),
            ),
            Text(
              '${menus.length}/$storeMenuMaxCount',
              style: ReplyTextStyles.bodySBold.copyWith(
                color: ReplyColors.main500,
              ),
            ),
          ],
        ),
        const SizedBox(height: ReplySpacing.s8),
        if (menus.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: ReplySpacing.s24),
            child: Text(
              '아직 등록한 메뉴 및 서비스가 없어요',
              textAlign: TextAlign.center,
              style: ReplyTextStyles.bodyM.copyWith(color: ReplyColors.gray400),
            ),
          ),
        for (final (index, menu) in menus.indexed) ...[
          if (index > 0) const SizedBox(height: ReplySpacing.s4),
          _MenuRow(
            key: ValueKey(menu),
            name: menu,
            showDivider: index < menus.length - 1,
            onRemove: () => onRemove(menu),
          ),
        ],
      ],
    );
  }
}

/// 다 채운 입력칸. 누르면 안내를 띄우는 버튼으로 읽힌다.
class _FullInput extends StatelessWidget {
  const _FullInput({required this.onPressed, required this.child});
  final VoidCallback? onPressed;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
    label: onPressed == null ? null : '더 추가할 수 없어요',
    button: onPressed == null ? null : true,
    excludeSemantics: onPressed != null,
    onTap: onPressed,
    child: GestureDetector(onTap: onPressed, child: child),
  );
}

class _MenuRow extends StatelessWidget {
  const _MenuRow({
    super.key,
    required this.name,
    required this.showDivider,
    required this.onRemove,
  });

  static const _touchSize = Size(44, 52);
  static const _buttonExtent = 32.0;

  final String name;
  final bool showDivider;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      border: showDivider
          ? const Border(bottom: BorderSide(color: ReplyColors.gray100))
          : null,
    ),
    child: Padding(
      padding: EdgeInsets.only(bottom: showDivider ? 1 : 0),
      child: Row(
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: ReplySpacing.s10),
              child: Text(
                name,
                style: ReplyTextStyles.bodyM.copyWith(color: ReplyColors.black),
              ),
            ),
          ),
          IconButton(
            tooltip: '$name 삭제',
            onPressed: onRemove,
            padding: EdgeInsets.zero,
            alignment: Alignment.centerRight,
            style: IconButton.styleFrom(
              fixedSize: _touchSize,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            icon: const DecoratedBox(
              decoration: BoxDecoration(
                color: ReplyColors.gray100,
                borderRadius: ReplyRadius.r16,
              ),
              child: SizedBox.square(
                dimension: _buttonExtent,
                child: Center(
                  child: ReplyIcon(
                    ReplyGlyph.close,
                    size: 14,
                    color: ReplyColors.gray600,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
