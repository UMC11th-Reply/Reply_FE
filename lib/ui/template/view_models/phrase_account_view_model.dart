import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/repositories/phrase_repository.dart';
import '../../../domain/models/phrase_account.dart';
import 'phrase_categories_view_model.dart';

/// 기본 문구를 어느 계정의 것으로 보여 줄지 정한다.
///
/// 로그인 자체는 다루지 않는다. 로그인 상태가 바뀔 때 로그인 쪽에서 아래 함수를
/// 부른다. 화면에는 바로 반영하고, 기기에 저장하지 못하면 Future가 오류로 끝난다.
class PhraseAccountViewModel extends AsyncNotifier<PhraseAccount> {
  PhraseAccount? _changed;

  /// 상태를 바꿀 때마다 늘어난다. 기다리는 동안 다른 변경이 있었는지 확인하는 데 쓴다.
  int _revision = 0;

  @override
  Future<PhraseAccount> build() async {
    final saved = await ref.watch(phraseRepositoryProvider).fetchAccount();
    // 읽는 동안 로그인 상태가 바뀌었으면 저장돼 있던 예전 계정으로 되돌리지 않는다.
    return _changed ?? saved;
  }

  /// 로그인했거나 저장된 로그인을 되살렸을 때. accountId는 계정마다 바뀌지 않는 회원 번호다.
  Future<void> signIn(String accountId) =>
      _change(PhraseAccount.signedIn(accountId));

  /// 오래 쓰지 않아 자동으로 로그아웃됐거나, 앱을 켰는데 유효한 로그인이 없을 때.
  /// 직전 계정의 문구를 계속 보여 준다. 직접 로그아웃한 상태면 그대로 둔다.
  Future<void> expire() async {
    final revision = _revision;
    final id = (state.value ?? await future).id;
    // 저장된 계정을 읽는 동안 새로 로그인했으면 그 계정을 만료시키지 않는다.
    if (id == null || revision != _revision) return;
    await _change(PhraseAccount.expired(id));
  }

  /// 직접 로그아웃했을 때. 계정의 문구는 지우지 않고 숨긴다.
  /// 실패하면 이전 상태로 돌아가므로 다시 부른다.
  Future<void> signOut() => _signOut(state.value);

  /// 탈퇴에 성공한 뒤. 그 계정의 문구를 기기에서 지우고, 지금 계정이면 로그아웃한다.
  /// 실패하면 이전 상태로 돌아가므로 같은 accountId로 다시 부른다.
  Future<void> withdraw(String accountId) async {
    final revision = _revision;
    final repository = ref.read(phraseRepositoryProvider);
    // 계정을 읽다가 실패해도 삭제 오류가 처리되지 않은 채 남지 않게 한다.
    final deleted = repository.delete(accountId)..ignore();
    // 같은 계정으로 다시 가입해도 지우기 전의 목록이 남아 있지 않게 한다.
    ref.invalidate(phraseCategoriesViewModelProvider(accountId));
    final current = state.value ?? await repository.fetchAccount();
    // 다른 계정이거나, 계정을 읽는 동안 새로 로그인했으면 로그인 상태는 그대로 둔다.
    if (revision != _revision || current.id != accountId) return deleted;
    await _signOut(current, after: deleted);
  }

  /// [after]까지 끝난 뒤에 저장한다. 그 전에 실패하면 기기에는 이전 계정이 남아 있어,
  /// 앱을 다시 켜도 누구의 문구를 지워야 하는지 알 수 있다.
  Future<void> _signOut(PhraseAccount? previous, {Future<void>? after}) async {
    const signedOut = PhraseAccount.signedOut();
    final revision = _show(signedOut);
    try {
      await after;
      // 기다리는 동안 새로 로그인했으면 덮어쓰지 않는다.
      if (revision != _revision) return;
      await ref.read(phraseRepositoryProvider).saveAccount(signedOut);
    } catch (_) {
      if (ref.mounted && revision == _revision) {
        if (previous == null) {
          // 이전 상태를 모르면 기기에 저장된 값을 다시 읽는다.
          _changed = null;
          ref.invalidateSelf();
        } else {
          _show(previous);
        }
      }
      rethrow;
    }
  }

  Future<void> _change(PhraseAccount account) {
    _show(account);
    return ref.read(phraseRepositoryProvider).saveAccount(account);
  }

  int _show(PhraseAccount account) {
    _changed = account;
    state = AsyncData(account);
    return ++_revision;
  }
}

final phraseAccountProvider =
    AsyncNotifierProvider<PhraseAccountViewModel, PhraseAccount>(
      PhraseAccountViewModel.new,
      retry: (_, _) => null,
    );
