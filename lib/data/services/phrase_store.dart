import 'package:shared_preferences/shared_preferences.dart';

/// 기본 문구를 기기에 문자열 하나로 저장한다.
///
/// 키보드와 함께 쓰게 되면 이 클래스에서 저장 위치를 App Group으로 바꾼다.
class PhraseStore {
  static const _key = 'phrase_categories';

  late final _preferences = SharedPreferencesAsync();

  /// 저장한 적이 없으면 null이다.
  Future<String?> read() async => _preferences.getString(_key);

  Future<void> write(String value) async => _preferences.setString(_key, value);
}
