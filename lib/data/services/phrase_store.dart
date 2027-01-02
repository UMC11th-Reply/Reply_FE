import 'package:shared_preferences/shared_preferences.dart';

/// 계정별 기본 문구와 지금 보여 줄 계정을 기기에 저장한다.
///
/// 키보드도 같은 키를 읽는다(`SavedPhrases.swift`). App Group이 정해지면
/// 이 클래스에서 저장 위치를 바꾼다.
///
/// 계정을 나누기 전에는 `phrase_categories` 키 하나에 저장했다. 누구의 문구인지
/// 알 수 없으므로 어떤 계정에도 옮기지 않고, 지우거나 덮어쓰지도 않는다.
class PhraseStore {
  static const _accountKey = 'phrase_account';

  // ID에 구분자가 들어 있어도 다른 계정의 키와 겹치지 않게 한다.
  static String _categoriesKey(String accountId) =>
      'phrase_categories/${Uri.encodeComponent(accountId)}';

  late final _preferences = SharedPreferencesAsync();

  /// 저장한 적이 없으면 null이다.
  Future<String?> readAccount() async => _preferences.getString(_accountKey);

  Future<void> writeAccount(String value) async =>
      _preferences.setString(_accountKey, value);

  /// 저장한 적이 없으면 null이다.
  Future<String?> readCategories(String accountId) async =>
      _preferences.getString(_categoriesKey(accountId));

  Future<void> writeCategories(String accountId, String value) async =>
      _preferences.setString(_categoriesKey(accountId), value);

  Future<void> removeCategories(String accountId) async =>
      _preferences.remove(_categoriesKey(accountId));
}
