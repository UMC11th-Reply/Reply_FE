import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/reply_tokens.dart';
import '../view_models/phrase_account_view_model.dart';

/// 로그인한 계정이 있을 때만 기본 문구 관리 화면을 보여 준다 (AUTH-05).
///
/// 화면을 보는 중에 로그인이 풀려도 문구를 바로 치우고 온보딩으로 보낸다.
class PhraseAccountGate extends ConsumerWidget {
  const PhraseAccountGate({super.key, required this.builder});

  final Widget Function(String accountId) builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final account = ref.watch(phraseAccountProvider);
    // 계정이 바뀌면 적던 내용이 넘어가지 않도록 화면을 새로 만든다.
    if (account.value?.managedId case final id?) {
      return KeyedSubtree(key: ValueKey(id), child: builder(id));
    }
    if (!account.isLoading) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) context.go('/onboarding');
      });
    }
    return const ColoredBox(color: ReplyColors.background);
  }
}
