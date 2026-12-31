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
    final changed = _changed;
    final id = (state.value ?? await future).id;
    // 저장된 계정을 읽는 동안 새로 로그인했으면 그 계정을 만료시키지 않는다.
    if (id == null || !identical(changed, _changed)) return;
    await _change(PhraseAccount.expired(id));
  }

  /// 직접 로그아웃했을 때. 계정의 문구는 지우지 않고 숨긴다.
  Future<void> signOut() => _change(const PhraseAccount.signedOut());

  /// 탈퇴에 성공한 뒤. 그 계정의 문구를 기기에서 지운다. 실패하면 다시 불러도 된다.
  Future<void> withdraw(String accountId) async {
    final current = state.value;
    final deleted = ref.read(phraseRepositoryProvider).delete(accountId);
    // 같은 계정으로 다시 가입해도 지우기 전의 목록이 남아 있지 않게 한다.
    ref.invalidate(phraseCategoriesViewModelProvider(accountId));
    await Future.wait([
      deleted,
      if (current == null || current.id == accountId) signOut(),
    ]);
  }

  Future<void> _change(PhraseAccount account) {
    _changed = account;
    state = AsyncData(account);
    return ref.read(phraseRepositoryProvider).saveAccount(account);
  }
}

final phraseAccountProvider =
    AsyncNotifierProvider<PhraseAccountViewModel, PhraseAccount>(
      PhraseAccountViewModel.new,
      retry: (_, _) => null,
    );
