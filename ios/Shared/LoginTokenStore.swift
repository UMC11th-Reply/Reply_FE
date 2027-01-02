import Foundation
import Security

struct LoginTokens: Codable {
  let accessToken: String
  let refreshToken: String
}

/// 앱과 키보드가 함께 쓰는 로그인 토큰을 Keychain에 저장한다. 다른 기기로 옮겨지지 않는다.
///
/// 두 타깃의 entitlements에서 공유 그룹이 첫 번째라 그룹을 지정하지 않아도 공유 그룹에 저장된다.
enum LoginTokenStore {
  private static let query: [CFString: Any] = [
    kSecClass: kSecClassGenericPassword,
    kSecAttrService: "reply.login",
    kSecAttrAccount: "tokens",
  ]

  /// 저장된 토큰이 없으면 로그아웃한 상태다.
  static func read() -> (status: OSStatus, tokens: LoginTokens?) {
    var item: CFTypeRef?
    let status = SecItemCopyMatching(
      query.merging([kSecReturnData: true]) { $1 } as CFDictionary, &item)
    let tokens = (item as? Data).flatMap { try? JSONDecoder().decode(LoginTokens.self, from: $0) }
    return (status, tokens)
  }

  static func write(_ tokens: LoginTokens) -> OSStatus {
    guard let data = try? JSONEncoder().encode(tokens) else { return errSecParam }
    let value: [CFString: Any] = [
      kSecValueData: data,
      kSecAttrAccessible: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly,
    ]
    let status = SecItemUpdate(query as CFDictionary, value as CFDictionary)
    guard status == errSecItemNotFound else { return status }
    return SecItemAdd(query.merging(value) { $1 } as CFDictionary, nil)
  }

  static func clear() -> OSStatus { SecItemDelete(query as CFDictionary) }
}
