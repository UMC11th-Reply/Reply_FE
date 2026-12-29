import Foundation
import XCTest
@testable import ReplyKeyboardUI

final class KeyboardAIRequestTests: XCTestCase {
  func testUnavailableReason() {
    var request = KeyboardAIRequest()
    XCTAssertNil(request.unavailableReason(hasAccess: true, online: true))
    XCTAssertEqual(request.unavailableReason(hasAccess: false, online: true), "전체 접근 필요")
    XCTAssertEqual(request.unavailableReason(hasAccess: true, online: false), "인터넷 연결 필요")
    request.signedIn = false
    XCTAssertEqual(request.unavailableReason(hasAccess: true, online: true), "로그인 필요")
  }

  func testSuccessBeforeDeadline() async throws {
    try await KeyboardAIRequest(response: {}).perform()
  }

  func testFailureIsNotTreatedAsSuccess() async {
    let request = KeyboardAIRequest { throw URLError(.badServerResponse) }
    do {
      try await request.perform()
      XCTFail("실패한 응답을 완료 처리했습니다.")
    } catch {
      XCTAssertEqual((error as? URLError)?.code, .badServerResponse)
    }
  }

  func testTimeoutReturnsBeforeResponseThatIgnoresCancellation() async {
    XCTAssertEqual(KeyboardAIRequest.timeout, 10_000_000_000)
    let request = KeyboardAIRequest {
      // 취소 신호와 무관하게 뒤늦게 돌아오는 응답입니다.
      await withCheckedContinuation { continuation in
        DispatchQueue.global().asyncAfter(deadline: .now() + 2) { continuation.resume() }
      }
    }
    let start = ProcessInfo.processInfo.systemUptime
    do {
      try await request.perform(timeout: 10_000_000)
      XCTFail("응답 제한 시간이 지났습니다.")
    } catch {
      XCTAssertEqual((error as? URLError)?.code, .timedOut)
      XCTAssertLessThan(ProcessInfo.processInfo.systemUptime - start, 1)
    }
  }

  func testLeavingTheScreenCancelsWithoutReportingFailure() async {
    let started = expectation(description: "응답 대기 시작")
    let cancelled = expectation(description: "진행 중인 응답 취소")
    let request = KeyboardAIRequest {
      started.fulfill()
      do {
        try await Task.sleep(nanoseconds: 3_000_000_000)
      } catch is CancellationError {
        cancelled.fulfill()
        throw CancellationError()
      }
    }
    let task = Task { try await request.perform() }
    await fulfillment(of: [started], timeout: 1)
    task.cancel()
    await fulfillment(of: [cancelled], timeout: 1)
    do {
      try await task.value
      XCTFail("취소된 요청이 성공했습니다.")
    } catch {
      XCTAssertTrue(error is CancellationError)
    }
  }
}
