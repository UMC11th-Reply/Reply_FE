import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/reply_icon.dart';
import '../../core/reply_inputs.dart';
import '../../core/reply_tokens.dart';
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
        MenuAddResult.empty => '메뉴 이름을 적어 주세요',
        MenuAddResult.tooLong => '메뉴는 $menuNameMaxLength자까지 쓸 수 있어요',
        MenuAddResult.duplicated => '이미 등록한 메뉴예요',
      };
    });
    return result == MenuAddResult.added;
  }

  Future<bool> _save() async {
    // 입력칸에 적어 두고 추가하지 않은 메뉴도 함께 저장한다.
    if (_input.text.trim().isNotEmpty && !_add(_input.text)) return false;
    return _viewModel.save();
  }

  @override
  Widget build(BuildContext context) => StoreFormScaffold<List<String>>(
    title: '메뉴 등록',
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
        // 이어서 여러 메뉴를 적을 수 있게 키보드를 닫지 않는다.
        if (_add(name)) _focus.requestFocus();
      },
      onInputChanged: () => setState(() => _error = null),
      onRemove: _viewModel.remove,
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
    required this.onRemove,
  });

  final List<String> menus;
  final TextEditingController input;
  final FocusNode focus;
  final String? error;
  final ValueChanged<String> onAdd;
  final VoidCallback onInputChanged;
  final ValueChanged<String> onRemove;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      ReplyInputField.add(
        controller: input,
        focusNode: focus,
        placeholder: '예) 딸기 라떼',
        maxLength: menuNameMaxLength,
        onConfirm: onAdd,
        onChanged: (_) => onInputChanged(),
      ),
      if (error case final error?) ...[
        const SizedBox(height: ReplySpacing.s8),
        StoreErrorText(error),
      ],
      const SizedBox(height: ReplySpacing.s24),
      Wrap(
        spacing: ReplySpacing.s4,
        children: [
          Text(
            '등록한 메뉴',
            style: ReplyTextStyles.bodySBold.copyWith(
              color: ReplyColors.gray800,
            ),
          ),
          Text(
            '${menus.length}',
            style: ReplyTextStyles.bodySBold.copyWith(
              color: ReplyColors.main500,
            ),
          ),
        ],
      ),
      const SizedBox(height: ReplySpacing.s4),
      if (menus.isEmpty)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: ReplySpacing.s24),
          child: Text(
            '아직 등록한 메뉴가 없어요',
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
