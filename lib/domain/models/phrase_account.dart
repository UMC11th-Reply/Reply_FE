import 'package:flutter/foundation.dart';

/// 이 기기에서 기본 문구를 보여 줄 계정 (AUTH-05).
@immutable
class PhraseAccount {
  const PhraseAccount.signedIn(String this.id) : isExpired = false;

  /// 자동 로그인이 만료된 상태. 직전 계정의 문구를 계속 보여 준다.
  const PhraseAccount.expired(String this.id) : isExpired = true;

  /// 직접 로그아웃했거나 로그인한 적이 없는 상태. 초기 기본 문구만 보여 준다.
  const PhraseAccount.signedOut() : id = null, isExpired = false;

  /// 문구를 보여 줄 계정. null이면 초기 기본 문구를 보여 준다.
  final String? id;
  final bool isExpired;

  /// 앱에서 문구를 관리할 수 있는 계정. 로그인 중일 때만 있다.
  String? get managedId => isExpired ? null : id;

  @override
  bool operator ==(Object other) =>
      other is PhraseAccount && other.id == id && other.isExpired == isExpired;

  @override
  int get hashCode => Object.hash(id, isExpired);
}
