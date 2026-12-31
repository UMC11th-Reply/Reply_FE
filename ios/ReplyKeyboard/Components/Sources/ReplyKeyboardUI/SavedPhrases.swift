import Foundation

/// 앱이 기기에 저장한 기본 문구를 읽습니다. 키와 형식은 앱의 `PhraseStore`, `LocalPhraseRepository`와 같습니다.
extension PhraseCategory {
  /// 로그인 상태에 따라 보여 줄 문구입니다(AUTH-05).
  ///
  /// 로그인 중이거나 자동 로그인이 만료됐으면 그 계정의 문구를, 직접 로그아웃했거나 읽을 수 없으면
  /// 초기 기본 문구를 돌려줍니다. 저장소에는 직접 접근하지 않고, 키를 받아 저장된 값을 돌려주는
  /// `read`를 확장이 넘깁니다. 읽기만 하므로 전체 접근이 꺼져 있어도 씁니다.
  public static func saved(_ read: (String) -> String?) -> [PhraseCategory] {
    guard let account = read("phrase_account"),
      let account = try? JSONDecoder().decode(SavedAccount.self, from: Data(account.utf8)),
      account.version == 1, let id = account.accountId, !id.isEmpty,
      let key = id.addingPercentEncoding(withAllowedCharacters: unescaped),
      let items = object(read("phrase_categories/\(key)"))?["categories"] as? [Any]
    else { return defaults }
    let categories = items.compactMap { item -> PhraseCategory? in
      guard let item = item as? [String: Any], let name = item["name"] as? String, !name.isBlank,
        let phrases = item["phrases"] as? [Any]
      else { return nil }
      let texts = phrases.compactMap { ($0 as? [String: Any])?["text"] as? String }
      return PhraseCategory(name, phrases: texts.filter { !$0.isBlank })
    }
    return categories.isEmpty ? defaults : categories
  }

  /// 앱이 읽지 못하는 값이면 여기서도 읽지 않습니다. `expired`는 보여 줄 문구를 바꾸지 않지만,
  /// 없거나 참·거짓이 아니면 앱이 로그아웃으로 보므로 함께 확인합니다.
  private struct SavedAccount: Decodable {
    let version: Int
    let accountId: String?
    let expired: Bool
  }

  /// Dart의 `Uri.encodeComponent`가 그대로 두는 글자입니다.
  private static let unescaped = CharacterSet(
    charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_.!~*'()")

  private static func object(_ source: String?) -> [String: Any]? {
    guard let source,
      let object = try? JSONSerialization.jsonObject(with: Data(source.utf8)) as? [String: Any],
      object["version"] as? Int == 1
    else { return nil }
    return object
  }
}

extension String {
  fileprivate var isBlank: Bool { allSatisfy(\.isWhitespace) }
}
