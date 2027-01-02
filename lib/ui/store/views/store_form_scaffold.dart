import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/reply_buttons.dart';
import '../../core/reply_feedback.dart';
import '../../core/reply_keyboard.dart';
import '../../core/reply_navigation.dart';
import '../../core/reply_tokens.dart';
import '../../history/widgets/reply_history_widgets.dart';
import '../view_models/store_draft_view_model.dart';

Future<bool> confirmDiscardStoreChanges(BuildContext context) async {
  FocusScope.of(context).unfocus();
  final leave = await showDialog<bool>(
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
  return leave == true;
}

/// 마이에서 여는 가게 정보 화면의 공통 틀. 불러오기, 저장, 나가기 확인을 맡는다.
class StoreFormScaffold<T> extends StatelessWidget {
  const StoreFormScaffold({
    super.key,
    required this.title,
    required this.draft,
    required this.onRetry,
    required this.onSave,
    required this.builder,
    this.hasPendingInput = false,
    this.savedMessage,
  });

  final String title;
  final AsyncValue<StoreDraft<T>> draft;
  final VoidCallback onRetry;
  final Future<bool> Function() onSave;
  final Widget Function(BuildContext context, T value) builder;

  /// 입력칸에 적었지만 아직 값에 넣지 않은 내용이 있으면 true.
  final bool hasPendingInput;

  /// 저장하고 돌아간 화면에 띄울 토스트.
  final String? savedMessage;

  Future<void> _save(BuildContext context) async {
    FocusScope.of(context).unfocus();
    if (!await onSave() || !context.mounted) return;
    if (savedMessage case final message?) showReplyToast(context, message);
    _leave(context);
  }

  void _leave(BuildContext context) {
    if (Navigator.canPop(context)) {
      Navigator.pop(context);
    } else {
      GoRouter.maybeOf(context)?.go('/my');
    }
  }

  Future<void> _back(BuildContext context) async {
    final value = draft.value;
    if (value != null && value.isSaving) return;
    if (value != null && (value.isDirty || hasPendingInput)) {
      final leave = await confirmDiscardStoreChanges(context);
      if (!leave || !context.mounted) return;
    }
    _leave(context);
  }

  @override
  Widget build(BuildContext context) {
    final value = draft.value;
    return PopScope(
      canPop:
          value == null ||
          !(value.isDirty || value.isSaving || hasPendingInput),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back(context);
      },
      child: Scaffold(
        backgroundColor: ReplyColors.background,
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              ReplyTopBar(title: title, onBack: () => _back(context)),
              Expanded(
                child: switch (draft) {
                  AsyncValue(:final value?) => SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(
                      ReplySpacing.s20,
                      ReplySpacing.s16,
                      ReplySpacing.s20,
                      ReplySpacing.s24,
                    ),
                    child: StoreFormLock(
                      locked: value.isSaving,
                      child: builder(context, value.value),
                    ),
                  ),
                  AsyncError(isLoading: false) => _LoadFailure(
                    onRetry: onRetry,
                  ),
                  _ => const Center(
                    child: CircularProgressIndicator(
                      color: ReplyColors.main500,
                      semanticsLabel: '불러오는 중',
                    ),
                  ),
                },
              ),
              if (value != null)
                StoreFormBottom(
                  color: ReplyColors.white,
                  padding: const EdgeInsets.fromLTRB(
                    ReplySpacing.s20,
                    ReplySpacing.s12,
                    ReplySpacing.s20,
                    0,
                  ),
                  bottomInset: formBottomInset(context),
                  saveFailed: value.saveFailed,
                  children: [
                    ReplyButton.primary(
                      label: '저장',
                      onPressed: value.canSave ? () => _save(context) : null,
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 저장하는 동안 입력을 막아 화면의 값과 저장하는 값이 달라지지 않게 한다.
class StoreFormLock extends StatelessWidget {
  const StoreFormLock({super.key, required this.locked, required this.child});
  final bool locked;
  final Widget child;

  @override
  Widget build(BuildContext context) => AbsorbPointer(
    absorbing: locked,
    child: ExcludeFocus(excluding: locked, child: child),
  );
}

/// 화면 아래에 고정하는 버튼 영역. 저장 실패 문구를 버튼 위에 보여 준다.
class StoreFormBottom extends StatelessWidget {
  const StoreFormBottom({
    super.key,
    required this.padding,
    required this.bottomInset,
    required this.saveFailed,
    required this.children,
    this.color = Colors.transparent,
  });

  final Color color;
  final EdgeInsets padding;

  /// 화면에서 [formBottomInset]으로 구한 값.
  final double bottomInset;
  final bool saveFailed;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: color,
    child: Padding(
      padding: padding.copyWith(bottom: bottomInset),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (saveFailed)
            const Padding(
              padding: EdgeInsets.only(bottom: ReplySpacing.s8),
              child: StoreErrorText(
                '저장하지 못했어요. 잠시 후 다시 시도해 주세요',
                textAlign: TextAlign.center,
              ),
            ),
          ...children,
        ],
      ),
    ),
  );
}

class StoreErrorText extends StatelessWidget {
  const StoreErrorText(this.message, {super.key, this.textAlign});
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

class _LoadFailure extends StatelessWidget {
  const _LoadFailure({required this.onRetry});
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(ReplySpacing.s20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: ReplySpacing.s16,
        children: [
          Text(
            '가게 정보를 불러오지 못했어요',
            textAlign: TextAlign.center,
            style: ReplyTextStyles.bodyM.copyWith(color: ReplyColors.gray600),
          ),
          ReplyButton.pill(
            label: '다시 시도',
            type: ReplyPillType.dark,
            onPressed: onRetry,
          ),
        ],
      ),
    ),
  );
}
