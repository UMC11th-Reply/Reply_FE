import Foundation

/// 정중 변환과 답글 생성이 공유하는 요청 조건과 응답 제한 시간입니다.
public struct KeyboardAIRequest: Sendable {
  static let timeout: UInt64 = 10_000_000_000
  public var signedIn = true  // 계정 연동 전 목 상태
  private let response: @Sendable () async throws -> Void

  public init(response: @escaping @Sendable () async throws -> Void = {
    try await Task.sleep(nanoseconds: 1_200_000_000)
  }) {
    self.response = response
  }

  public func unavailableReason(hasAccess: Bool, online: Bool) -> String? {
    if !hasAccess { return "전체 접근 필요" }
    if !online { return "인터넷 연결 필요" }
    if !signedIn { return "로그인 필요" }
    return nil
  }

  public func perform() async throws {
    try await perform(timeout: Self.timeout)
  }

  func perform(timeout: UInt64) async throws {
    try Task.checkCancellation()
    try await withThrowingTaskGroup(of: Void.self) { group in
      group.addTask { try await response() }
      group.addTask {
        try await Task.sleep(nanoseconds: timeout)
        throw URLError(.timedOut)
      }
      defer { group.cancelAll() }
      try await group.next()
      try Task.checkCancellation()
    }
  }
}
