import 'package:flutter/foundation.dart';

/// 이 기기에서 기본 문구를 보여 줄 계정 (AUTH-05).
@immutable
class PhraseAccount {
  const PhraseAccount.signedIn(String this.id)
    : isExpired = false,
      isUnknown = false;

  /// 자동 로그인이 만료된 상태. 직전 계정의 문구를 계속 보여 준다.
  const PhraseAccount.expired(String this.id)
    : isExpired = true,
      isUnknown = false;

  /// 직접 로그아웃했거나 로그인한 적이 없는 상태. 초기 기본 문구만 보여 준다.
  const PhraseAccount.signedOut()
    : id = null,
      isExpired = false,
      isUnknown = false;

  /// 로그인은 돼 있지만 누구인지 모르는 상태. 다른 계정의 문구가 보이지 않게 초기 기본 문구만
  /// 보여 준다. 기기에는 로그아웃과 같게 저장한다.
  const PhraseAccount.unknown()
    : id = null,
      isExpired = false,
      isUnknown = true;

  /// 문구를 보여 줄 계정. null이면 초기 기본 문구를 보여 준다.
  final String? id;
  final bool isExpired;
  final bool isUnknown;

  /// 앱에서 문구를 관리할 수 있는 계정. 로그인 중일 때만 있다.
  String? get managedId => isExpired ? null : id;

  @override
  bool operator ==(Object other) =>
      other is PhraseAccount &&
      other.id == id &&
      other.isExpired == isExpired &&
      other.isUnknown == isUnknown;

  @override
  int get hashCode => Object.hash(id, isExpired, isUnknown);
}
