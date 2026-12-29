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
    // 응답이 취소에 협조하지 않아도 제한 시간에 반환합니다. 먼저 도착한 종료 신호만 유효합니다.
    let (completion, signal) = AsyncThrowingStream<Void, Error>.makeStream()
    let request = Task {
      do {
        try Task.checkCancellation()
        try await response()
        signal.finish()
      } catch {
        signal.finish(throwing: error)
      }
    }
    let deadline = Task {
      try await Task.sleep(nanoseconds: timeout)
      signal.finish(throwing: URLError(.timedOut))
    }
    defer {
      request.cancel()
      deadline.cancel()
    }
    var iterator = completion.makeAsyncIterator()
    _ = try await iterator.next()
    try Task.checkCancellation()
  }
}
