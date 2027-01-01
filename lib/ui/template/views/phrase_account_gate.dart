import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/reply_tokens.dart';
import '../../store/views/notice_scaffold.dart';
import '../view_models/phrase_account_view_model.dart';

/// 로그인한 계정이 있을 때만 기본 문구 관리 화면을 보여 준다 (AUTH-05).
///
/// 화면을 보는 중에 로그인이 풀려도 문구를 바로 치우고 온보딩으로 보낸다.
class PhraseAccountGate extends ConsumerStatefulWidget {
  const PhraseAccountGate({super.key, required this.builder});

  final Widget Function(String accountId) builder;

  @override
  ConsumerState<PhraseAccountGate> createState() => _PhraseAccountGateState();
}

class _PhraseAccountGateState extends ConsumerState<PhraseAccountGate> {
  bool _isRetrying = false;

  Future<void> _retry() async {
    setState(() => _isRetrying = true);
    try {
      await ref.read(phraseAccountProvider.notifier).identify();
    } catch (_) {
      // 회원을 확인하지 못했으면 같은 안내를 다시 보여 준다.
    }
    if (mounted) setState(() => _isRetrying = false);
  }

  @override
  Widget build(BuildContext context) {
    final account = ref.watch(phraseAccountProvider);
    // 계정이 바뀌면 적던 내용이 넘어가지 않도록 화면을 새로 만든다.
    if (account.value?.managedId case final id?) {
      return KeyedSubtree(key: ValueKey(id), child: widget.builder(id));
    }
    // 로그인은 돼 있으므로 온보딩으로 보내지 않는다.
    if (account.value?.isUnknown ?? false) {
      return NoticeScaffold(
        title: '기본 문구 관리',
        onBack: () => leaveNotice(context, fallback: '/my'),
        body: _isRetrying
            ? const NoticeLoading()
            : NoticeMessage(message: '기본 문구를 불러오지 못했어요', onAction: _retry),
      );
    }
    if (!account.isLoading) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) context.go('/onboarding');
      });
    }
    return const ColoredBox(color: ReplyColors.background);
  }
}
