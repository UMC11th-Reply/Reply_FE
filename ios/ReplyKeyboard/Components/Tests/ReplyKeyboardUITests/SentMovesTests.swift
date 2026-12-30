import XCTest

@testable import ReplyKeyboardUI

/// 작은 글과 이동을 모두 조합해, 실제로 반영한 이동을 정답으로 두고 `SentMoves`의 판단을 확인합니다.
@MainActor
final class SentMovesTests: XCTestCase {
  /// 이동을 받는 입력창입니다. 자리는 UTF-16으로 셉니다.
  private struct Host {
    let unit: CursorDrag.Unit
    /// 글 밖으로 나가는 이동을 끝에서 멈춥니다. 아니면 무시합니다.
    let clamps: Bool
    /// 커서가 있는 줄에서 앞뒤로 보여 주는 글자 수입니다.
    let shows: Int
    private let units: [UInt16]
    private let stops: [Int]
    private(set) var cursor: Int

    init(_ text: String, cursor: Int, unit: CursorDrag.Unit, clamps: Bool, shows: Int) {
      self.unit = unit
      self.clamps = clamps
      self.shows = shows
      units = Array(text.utf16)
      let ends = text.reduce(into: [0]) { $0.append(($0.last ?? 0) + $1.utf16.count) }
      stops = unit == .character ? ends : Array(0...units.count)
      self.cursor = ends[cursor]
    }

    var before: String {
      let text = String(decoding: units[..<cursor], as: UTF16.self)
      let line = text.split(separator: "\n", omittingEmptySubsequences: false).last ?? ""
      return line.isEmpty && cursor > 0 ? "\n" : String(line.suffix(shows))
    }

    var after: String {
      let text = String(decoding: units[cursor...], as: UTF16.self)
      return String((text.split(separator: "\n", omittingEmptySubsequences: false).first ?? "").prefix(shows))
    }

    /// 지금 보이는 글의 범위입니다.
    var visible: ClosedRange<Int> { (cursor - before.utf16.count)...(cursor + after.utf16.count) }

    /// 커서가 움직였는지와 글 밖으로 나가려 했는지를 돌려줍니다.
    mutating func move(_ offset: Int) -> (isMoved: Bool, isOutside: Bool) {
      let old = cursor
      let target = (stops.firstIndex(of: cursor) ?? 0) + offset
      let isOutside = !stops.indices.contains(target)
      if clamps || !isOutside { cursor = stops[min(max(0, target), stops.count - 1)] }
      return (cursor != old, isOutside)
    }
  }

  private struct Failures {
    /// 움직일 이동이 남았는데 모두 반영됐다고 한 경우입니다.
    var early: [String] = []
    /// 아는 글 안에서 움직일 이동이 남았는데 0.3초만 기다리려고 한 경우입니다.
    var short: [String] = []
    /// 글이 비었거나 그대로 돌아왔는데 모두 반영됐다고 한 경우입니다.
    var blank: [String] = []
  }

  /// 이동을 모두 보낸 뒤 `groups`개씩 한꺼번에 반영하면서 그때마다 판단을 확인합니다.
  private func check(_ start: Host, _ offsets: [Int], _ groups: [Int], blinks: Bool, into failures: inout Failures) {
    let drag = CursorDrag(at: .zero, before: start.before, after: start.after, lineWidth: 353, fontSize: 17)
    var (host, sent) = (start, SentMoves(from: drag, text: (start.before, start.after)))
    offsets.forEach { sent.add($0) }
    var left = offsets[...]
    for count in groups {
      let name = "\(start) \(offsets) \(groups) 남은 이동 \(left.count - count)"
      if blinks {
        let isDone = sent.isApplied(before: "", after: "") || sent.isApplied(before: host.before, after: host.after)
        if isDone { failures.blank.append(name) }
      }
      left.prefix(count).forEach { _ = host.move($0) }
      left = left.dropFirst(count)
      let isDone = sent.isApplied(before: host.before, after: host.after)
      var rest = host
      let moves = left.map { offset in (rest.move(offset), rest.cursor) }
      if isDone {
        if moves.contains(where: \.0.isMoved) { failures.early.append(name) }
        return
      }
      let mustMove = moves.contains { move, cursor in
        !move.isOutside && (start.visible.contains(cursor) || host.visible.contains(cursor))
      }
      if mustMove, !sent.mustMove { failures.short.append(name) }
    }
  }

  private func check(_ texts: [String], shows: [Int] = [99, 2], _ offsets: [[Int]], _ groups: [[Int]]) -> Failures {
    var failures = Failures()
    for text in texts {
      for (unit, clamps) in [(CursorDrag.Unit.utf16, false), (.utf16, true), (.character, false), (.character, true)] {
        for shows in shows {
          for cursor in Set([0, 1, text.count / 2, text.count]) {
            let host = Host(text, cursor: cursor, unit: unit, clamps: clamps, shows: shows)
            for offsets in offsets {
              for groups in groups {
                check(host, offsets, groups, blinks: offsets.count == 2, into: &failures)
              }
            }
          }
        }
      }
    }
    return failures
  }

  private let pairs = [-4, -2, -1, 1, 2, 3].flatMap { first in [-4, -2, -1, 1, 2, 3].map { [first, $0] } }
  private let triples = [-4, -1, 1, 3].flatMap { first in
    [-4, -1, 1, 3].flatMap { second in [-4, -1, 1, 3].map { [first, second, $0] } }
  }

  /// 한글, 여러 가지 이모지, 결합 문자, 줄바꿈에서 이동이 남으면 끝내지도, 짧게 기다리지도 않습니다.
  func testWaitsWhileAnyMoveIsLeft() {
    let texts = ["가나다라", "가👍나다", "가👍🏽나", "나👨‍👩‍👧가", "🇰🇷🇺🇸가", "e\u{301}가나", "가\n\n나", "가나다라👍마"]
    for (offsets, groups) in [(pairs, [[1, 1], [2]]), (triples, [[1, 1, 1], [1, 2], [2, 1], [3]])] {
      let failures = check(texts, offsets, groups)
      XCTAssertEqual(failures.early.prefix(3), [])
      XCTAssertEqual(failures.short.prefix(3), [])
      XCTAssertEqual(failures.blank.prefix(3), [])
    }
  }

  /// 같은 글이 이어져 자리를 가릴 수 없어도 이동이 남으면 끝내지 않습니다. 모르는 곳에 똑같은 글이 있으면 0.3초만 기다릴 수는
  /// 있습니다.
  func testDoesNotFinishEarlyInRepeatedText() {
    let texts = ["가가가가", "👍👍👍", "가나\n가나", "가👍\n가👍"]
    for (offsets, groups) in [(pairs, [[1, 1], [2]]), (triples, [[1, 1, 1], [1, 2], [2, 1], [3]])] {
      let failures = check(texts, offsets, groups)
      XCTAssertEqual(failures.early.prefix(3), [])
      XCTAssertEqual(failures.blank.prefix(3), [])
    }
  }

  /// 보이는 글자로 세는 앱에서는 이모지 뒤의 글 끝이 UTF-16보다 가깝습니다. 단위를 섞으면 두 번째 이동에서 끝난 것으로 봅니다.
  func testCountsTextEndInEachUnit() {
    for (unit, offsets) in [(CursorDrag.Unit.character, [3, -4, -1]), (.utf16, [4, -5, -1])] {
      var host = Host("가나다라👍마", cursor: 4, unit: unit, clamps: true, shows: 99)
      let drag = CursorDrag(at: .zero, before: host.before, after: host.after, lineWidth: 353, fontSize: 17)
      var sent = SentMoves(from: drag, text: (host.before, host.after))
      offsets.forEach { sent.add($0) }
      let results = offsets.map { offset in
        _ = host.move(offset)
        return sent.isApplied(before: host.before, after: host.after)
      }
      XCTAssertEqual(results, [false, false, true], "\(unit)")
    }
  }

  /// 같은 쪽으로 보낸 이동은 한꺼번에 반영돼도 바로 알아봅니다.
  func testFinishesAtOnceWhenTextIsUnique() {
    for groups in [[1, 1, 1], [1, 2], [2, 1], [3]] {
      var host = Host("가나다라마바사", cursor: 1, unit: .utf16, clamps: false, shows: 99)
      let drag = CursorDrag(at: .zero, before: host.before, after: host.after, lineWidth: 353, fontSize: 17)
      var sent = SentMoves(from: drag, text: (host.before, host.after))
      for _ in 0..<3 { sent.add(1) }
      let results = groups.map { count in
        for _ in 0..<count { _ = host.move(1) }
        return sent.isApplied(before: host.before, after: host.after)
      }
      XCTAssertEqual(results, Array(repeating: false, count: groups.count - 1) + [true], "\(groups)")
    }
  }
}
