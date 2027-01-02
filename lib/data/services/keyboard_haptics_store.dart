import 'package:shared_preferences/shared_preferences.dart';

/// 설정의 키보드 진동 값을 기기에 남긴다. 처음에는 켜져 있다.
///
/// ponytail: 키보드 확장은 아직 이 값을 읽지 못한다. 앱과 확장이 함께 쓰는 저장소가 정해지면 옮긴다.
class KeyboardHapticsStore {
  static const _key = 'keyboard_haptics';
  final _preferences = SharedPreferencesAsync();

  Future<bool> read() async => await _preferences.getBool(_key) ?? true;

  Future<void> write(bool enabled) => _preferences.setBool(_key, enabled);
}
