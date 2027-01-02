import Flutter
import Security
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var keyboardChannel: KeyboardChannel?
  private var tokenChannel: TokenChannel?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    keyboardChannel = KeyboardChannel(
      messenger: engineBridge.applicationRegistrar.messenger()
    )
    tokenChannel = TokenChannel(
      messenger: engineBridge.applicationRegistrar.messenger()
    )
  }
}

/// 로그인 재발급 토큰을 Keychain에 저장한다. 다른 기기로 옮겨지지 않는다.
/// Dart 쪽은 lib/data/services/token_store.dart에 있다.
private final class TokenChannel {
  private let channel: FlutterMethodChannel
  private let query: [CFString: Any] = [
    kSecClass: kSecClassGenericPassword,
    kSecAttrService: "reply.auth",
    kSecAttrAccount: "refreshToken",
  ]

  init(messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(name: "reply/token", binaryMessenger: messenger)
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self else { return result(nil) }
      switch call.method {
      case "read":
        var item: CFTypeRef?
        let status = SecItemCopyMatching(
          self.query.merging([kSecReturnData: true]) { $1 } as CFDictionary, &item)
        let token = (item as? Data).flatMap { String(data: $0, encoding: .utf8) }
        self.finish(status, token, result)
      case "write":
        guard let token = call.arguments as? String else {
          return self.finish(errSecParam, nil, result)
        }
        let value: [CFString: Any] = [
          kSecValueData: Data(token.utf8),
          kSecAttrAccessible: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
        ]
        var status = SecItemUpdate(self.query as CFDictionary, value as CFDictionary)
        if status == errSecItemNotFound {
          status = SecItemAdd(self.query.merging(value) { $1 } as CFDictionary, nil)
        }
        self.finish(status, nil, result)
      case "clear":
        self.finish(SecItemDelete(self.query as CFDictionary), nil, result)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  /// 저장된 토큰이 없는 것은 오류로 보지 않는다.
  private func finish(_ status: OSStatus, _ token: String?, _ result: FlutterResult) {
    if status == errSecSuccess || status == errSecItemNotFound {
      result(token)
    } else {
      result(FlutterError(code: "KEYCHAIN", message: "\(status)", details: nil))
    }
  }
}

/// 온보딩의 키보드 설정·전환 안내에 필요한 상태를 전달한다.
/// Dart 쪽은 lib/data/services/keyboard_service.dart에 있다.
private final class KeyboardChannel {
  private let channel: FlutterMethodChannel
  private let keyboardID = "\(Bundle.main.bundleIdentifier ?? "").keyboard"
  private let resumeKey = "keyboardSetupResumeLocation"

  init(messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(name: "reply/keyboard", binaryMessenger: messenger)
    channel.setMethodCallHandler { [weak self] call, result in
      guard let self else { return result(nil) }
      switch call.method {
      case "isReplyEnabled":
        result(self.isReplyEnabled)
      case "openSettings":
        // 전체 접근을 바꾸면 iOS가 앱을 종료하므로 돌아올 화면을 남겨 둔다.
        UserDefaults.standard.set(call.arguments as? String, forKey: self.resumeKey)
        if let url = URL(string: UIApplication.openSettingsURLString) {
          UIApplication.shared.open(url)
        }
        result(nil)
      case "takeResumeLocation":
        result(UserDefaults.standard.string(forKey: self.resumeKey))
        UserDefaults.standard.removeObject(forKey: self.resumeKey)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
    let center = NotificationCenter.default
    center.addObserver(
      self, selector: #selector(keyboardShown),
      name: UIResponder.keyboardDidShowNotification, object: nil)
    center.addObserver(
      self, selector: #selector(keyboardChanged),
      name: UITextInputMode.currentInputModeDidChangeNotification, object: nil)
  }

  private var isReplyEnabled: Bool {
    let keyboards = UserDefaults.standard.stringArray(forKey: "AppleKeyboards") ?? []
    return keyboards.contains { $0.hasPrefix(keyboardID) }
  }

  /// 공개 API로는 다른 키보드와 구분할 수 없어 입력 모드의 identifier를 읽는다.
  /// iOS가 값을 주지 않으면 false로 두며, 사용자는 건너뛰기로 진행할 수 있다.
  private var isReplyActive: Bool {
    guard
      let mode = UIResponder.current?.textInputMode,
      mode.responds(to: NSSelectorFromString("identifier")),
      let identifier = mode.value(forKey: "identifier") as? String
    else { return false }
    return identifier.hasPrefix(keyboardID)
  }

  @objc private func keyboardShown() {
    channel.invokeMethod("keyboardShown", arguments: isReplyActive)
  }

  @objc private func keyboardChanged() {
    channel.invokeMethod("keyboardChanged", arguments: isReplyActive)
  }
}

extension UIResponder {
  private static weak var found: UIResponder?

  /// 지금 입력을 받고 있는 뷰.
  fileprivate static var current: UIResponder? {
    found = nil
    UIApplication.shared.sendAction(#selector(captureCurrent), to: nil, from: nil, for: nil)
    return found
  }

  @objc private func captureCurrent() {
    UIResponder.found = self
  }
}
