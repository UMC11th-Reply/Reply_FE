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

  func testTimeoutCancelsLateResponse() async {
    XCTAssertEqual(KeyboardAIRequest.timeout, 10_000_000_000)
    let request = KeyboardAIRequest { try await Task.sleep(nanoseconds: 1_000_000_000) }
    do {
      try await request.perform(timeout: 10_000_000)
      XCTFail("응답 제한 시간이 지났습니다.")
    } catch {
      XCTAssertEqual((error as? URLError)?.code, .timedOut)
    }
  }

  func testLeavingTheScreenCancelsWithoutReportingFailure() async {
    let task = Task { try await KeyboardAIRequest().perform() }
    task.cancel()
    do {
      try await task.value
      XCTFail("취소된 요청이 성공했습니다.")
    } catch {
      XCTAssertTrue(error is CancellationError)
    }
  }
}
