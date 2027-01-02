import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/repositories/auth_repository.dart';
import '../../../data/repositories/member_repository.dart';
import '../../../data/repositories/phrase_repository.dart';
import '../../../domain/models/phrase_account.dart';
import 'phrase_categories_view_model.dart';

/// 기본 문구를 어느 계정의 것으로 보여 줄지 정하고, 로그인 토큰과 어긋나지 않게 바꾼다.
///
/// 기기에 적힌 문구 계정은 항상 지금 토큰의 주인이거나 비어 있다. 그래서 로그인할 때는
/// 토큰보다 먼저 비우고, 로그아웃할 때도 토큰보다 먼저 비운다. 도중에 앱이 꺼지거나
/// 저장하지 못해도 다른 사람의 문구가 보이지 않는다.
class PhraseAccountViewModel extends AsyncNotifier<PhraseAccount> {
  PhraseAccount? _changed;

  /// 상태를 바꿀 때마다 늘어난다. 기다리는 동안 다른 변경이 있었는지 확인하는 데 쓴다.
  int _revision = 0;

  Future<void>? _running;
  bool _expiredWhileRunning = false;

  /// 로그인, 로그아웃, 탈퇴를 처리하는 중인지.
  bool get isBusy => _running != null;

  @override
  Future<PhraseAccount> build() async {
    final saved = await ref.watch(phraseRepositoryProvider).fetchAccount();
    // 읽는 동안 로그인 상태가 바뀌었으면 저장돼 있던 예전 계정으로 되돌리지 않는다.
    return _changed ?? saved;
  }

  /// 앱을 켰을 때 화면을 그리기 전에 부른다. [signedIn]은 저장된 토큰이 있는지다.
  Future<void> restore({required bool signedIn}) async {
    if (!signedIn) return expire();
    final PhraseAccount saved;
    try {
      saved = state.value ?? await future;
    } catch (_) {
      _show(const PhraseAccount.unknown());
      return;
    }
    final id = saved.id;
    if (id == null) {
      _show(const PhraseAccount.unknown());
    } else if (saved.isExpired) {
      // 토큰을 잠깐 읽지 못해 만료로 봤던 것이다.
      await signIn(id);
    }
  }

  /// 서버에서 회원 번호를 받아 계정을 맞추고 그 번호를 돌려준다. 받지 못하면 그대로 두고
  /// 오류로 끝난다. 기다리는 동안 계정이 바뀌었으면 결과를 버리고 null을 돌려준다.
  Future<String?> identify() async {
    final revision = _revision;
    bool isStale() => isBusy || revision != _revision || !ref.mounted;
    final String id;
    try {
      id = await ref.read(memberRepositoryProvider).fetchMyId();
    } on SignedOutException {
      if (!isStale()) await _endRejectedLogin();
      rethrow;
    }
    if (isStale()) return null;
    if (state.value != PhraseAccount.signedIn(id)) await signIn(id);
    return id;
  }

  /// 새로 받은 토큰까지 거절됐을 때. 토큰을 지우고 자동 로그아웃과 똑같이 처리한다.
  Future<void> _endRejectedLogin() async {
    final auth = ref.read(authRepositoryProvider);
    await _exclusively(() async {
      await auth.logout();
      try {
        await _expire(state.value ?? await future);
      } catch (_) {
        // 토큰은 이미 지웠다. 저장하지 못해도 다음에 앱을 켤 때 다시 처리한다.
      }
    });
    if (!isBusy) auth.onExpired?.call();
  }

  /// 약관 동의까지 마친 [login]의 토큰을 저장하고 그 회원의 문구로 바꾼다.
  /// 하나라도 저장하지 못하면 로그인하지 않은 상태로 되돌리고 오류로 끝난다.
  /// 회원 번호를 받지 못한 것은 로그인을 막지 않는다. [identify]로 다시 확인한다.
  Future<void> logIn(LoginResult login) => _exclusively(() async {
    const unknown = PhraseAccount.unknown();
    final auth = ref.read(authRepositoryProvider);
    final repository = ref.read(phraseRepositoryProvider);
    final previous = state.value ?? await repository.fetchAccount();
    _show(unknown);
    try {
      await repository.saveAccount(unknown);
    } catch (_) {
      _show(previous);
      rethrow;
    }
    try {
      await auth.start(login);
      if (await _fetchMyId() case final id?) {
        final account = PhraseAccount.signedIn(id);
        await repository.saveAccount(account);
        _show(account);
      }
    } catch (_) {
      try {
        // 새 토큰이 남아 있으면 직전 계정으로 되돌리지 않는다.
        await auth.logout();
        await repository.saveAccount(previous);
        _show(previous);
      } catch (_) {
        // 누구의 문구도 보여 주지 않는 상태로 둔다.
      }
      rethrow;
    }
  });

  Future<String?> _fetchMyId() async {
    try {
      return await ref.read(memberRepositoryProvider).fetchMyId();
    } catch (error) {
      // 서버가 새 토큰을 거절했으면 로그인한 것으로 보지 않는다.
      if (_expiredWhileRunning || error is SignedOutException) rethrow;
      return null;
    }
  }

  /// [accountId]의 문구를 보여 준다. 계정마다 바뀌지 않는 회원 번호여야 한다.
  Future<void> signIn(String accountId) =>
      _change(PhraseAccount.signedIn(accountId));

  /// 오래 쓰지 않아 자동으로 로그아웃됐거나, 앱을 켰는데 유효한 로그인이 없을 때.
  /// 직전 계정의 문구를 계속 보여 준다. 직접 로그아웃한 상태면 그대로 둔다.
  Future<void> expire() async {
    if (isBusy) {
      _expiredWhileRunning = true;
      return;
    }
    final revision = _revision;
    final account = state.value ?? await future;
    // 저장된 계정을 읽는 동안 새로 로그인했으면 그 계정을 만료시키지 않는다.
    if (revision != _revision) return;
    await _expire(account);
  }

  Future<void> _expire(PhraseAccount account) async {
    if (account.id case final id?) {
      await _change(PhraseAccount.expired(id));
    } else if (account.isUnknown) {
      _show(const PhraseAccount.signedOut());
    }
  }

  /// 직접 로그아웃했을 때. 계정의 문구는 지우지 않고 숨긴 뒤 토큰을 지운다.
  /// 실패하면 이전 상태로 돌아가므로 다시 부른다.
  Future<void> signOut() => _exclusively(() => _signOut(state.value));

  /// 탈퇴할 때. 그 계정의 문구를 기기에서 지우고, 지금 계정이면 로그아웃한다.
  /// 탈퇴 API가 생기면 탈퇴에 성공한 뒤에 부른다.
  /// 실패하면 이전 상태로 돌아가므로 같은 accountId로 다시 부른다.
  Future<void> withdraw(String accountId) => _exclusively(() async {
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
  });

  /// [after]까지 끝난 뒤에 저장한다. 그 전에 실패하면 기기에는 이전 계정이 남아 있어,
  /// 앱을 다시 켜도 누구의 문구를 지워야 하는지 알 수 있다.
  Future<void> _signOut(PhraseAccount? previous, {Future<void>? after}) async {
    final auth = ref.read(authRepositoryProvider);
    final repository = ref.read(phraseRepositoryProvider);
    // 토큰을 지우기 전까지는 문구만 숨긴다.
    final revision = _show(const PhraseAccount.unknown());
    var saved = false;
    try {
      await after;
      // 기다리는 동안 새로 로그인했으면 덮어쓰지 않는다.
      if (revision != _revision) return;
      await repository.saveAccount(const PhraseAccount.signedOut());
      saved = true;
      await auth.logout();
      if (revision == _revision) _show(const PhraseAccount.signedOut());
    } catch (_) {
      if (ref.mounted && revision == _revision) {
        await _undoSignOut(previous, saved: saved);
      }
      rethrow;
    }
  }

  Future<void> _undoSignOut(
    PhraseAccount? previous, {
    required bool saved,
  }) async {
    if (previous == null) {
      if (saved) return;
      // 이전 상태를 모르면 기기에 저장된 값을 다시 읽는다.
      _changed = null;
      ref.invalidateSelf();
      return;
    }
    final account = switch (previous.id) {
      final id? when _expiredWhileRunning => PhraseAccount.expired(id),
      _ => previous,
    };
    try {
      if (saved) await ref.read(phraseRepositoryProvider).saveAccount(account);
      _show(account);
    } catch (_) {
      // 되돌리지 못하면 누구의 문구도 보여 주지 않는 상태로 둔다.
    }
  }

  /// 토큰을 바꾸는 작업은 하나씩 한다. 앞선 로그아웃이 새로 로그인한 토큰을 지우지 않게 한다.
  Future<void> _exclusively(Future<void> Function() change) async {
    while (_running != null) {
      await _running!.then((_) {}, onError: (_) {});
    }
    _expiredWhileRunning = false;
    final running = _running = change();
    try {
      await running;
    } finally {
      _running = null;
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
