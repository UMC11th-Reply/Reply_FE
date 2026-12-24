import 'package:flutter/services.dart';

/// iOS의 키보드 설정 상태를 확인한다. 네이티브 구현은 ios/Runner/AppDelegate.swift에 있다.
///
/// 전체 접근 허용 여부는 키보드 확장만 알 수 있어 여기서 확인하지 않는다.
/// 확장과 앱이 값을 공유할 App Group이 정해지면 추가한다.
class KeyboardService {
  const KeyboardService();

  static const channel = MethodChannel('reply/keyboard');

  Future<bool> isReplyEnabled() async =>
      await channel.invokeMethod<bool>('isReplyEnabled') ?? false;

  /// iPhone 설정의 Reply 화면을 연다.
  ///
  /// 전체 접근을 바꾸면 iOS가 앱을 종료한다. 다시 켜졌을 때 이어갈 수 있도록
  /// [resumeLocation]을 기기에 남긴다.
  Future<void> openSettings({required String resumeLocation}) =>
      channel.invokeMethod('openSettings', resumeLocation);

  /// [openSettings]가 남긴 화면 경로를 한 번만 꺼낸다. 없으면 null이다.
  Future<String?> takeResumeLocation() async {
    try {
      return await channel.invokeMethod<String>('takeResumeLocation');
    } on MissingPluginException {
      return null;
    }
  }

  /// 앱 안에서 키보드가 올라오거나 바뀔 때 [listener]를 부른다. null이면 멈춘다.
  void listen(
    void Function({required bool isReply, required bool shown})? listener,
  ) => channel.setMethodCallHandler(
    listener == null
        ? null
        : (call) async => switch (call.method) {
            'keyboardShown' => listener(
              isReply: call.arguments as bool,
              shown: true,
            ),
            'keyboardChanged' => listener(
              isReply: call.arguments as bool,
              shown: false,
            ),
            _ => null,
          },
  );
}
