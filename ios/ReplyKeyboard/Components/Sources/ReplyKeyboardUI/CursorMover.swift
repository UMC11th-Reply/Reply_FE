import UIKit

/// 스페이스바를 길게 누른 손가락을 따라 입력창의 커서를 옮깁니다.
///
/// 이동 하나가 입력창에 반영된 것을 확인한 뒤 그동안 손가락이 간 곳까지 한 번에 옮깁니다. 반영되기 전에 여러 번 보내면
/// 앞뒤 글과 커서가 어긋날 수 있습니다.
@MainActor
public final class CursorMover {
  private let proxy: () -> UITextDocumentProxy
  /// 입력창이 바뀌면 이동을 끝내려고 지금 입력창의 식별자를 묻습니다.
  private let document: () -> UUID?
  private var drag: CursorDrag?
  private var draggedDocument: UUID?
  /// 다음에 확인할 때를 정할 뿐입니다. 타이머가 없어도 보낸 이동이 아직 반영되지 않았을 수 있습니다.
  private var timer: Timer?
  /// 입력창에 보냈지만 모두 반영된 것은 아직 확인하지 못한 이동입니다.
  private var unapplied: SentMoves?
  private(set) var textBeforeMove: (before: String, after: String)?
  /// 이미 보낸 이동이 반영되면 부르려고 기다리는 동작입니다.
  private var afterMove: (() -> Void)?
  /// 앞선 이동에서 알게 된 글과 이동 단위입니다. 키보드가 닫히거나 입력창이 바뀌면 지웁니다.
  private var previous: (document: UUID, drag: CursorDrag)?

  public var isActive: Bool { drag != nil }

  public init(proxy: @escaping () -> UITextDocumentProxy, document: @escaping () -> UUID?) {
    self.proxy = proxy
    self.document = document
  }

  /// `lineWidth`와 `fontSize`는 입력창의 한 줄 폭과 글자 크기를 어림한 값입니다.
  public func start(at point: CGPoint, lineWidth: CGFloat, fontSize: CGFloat) -> Bool {
    let document = document()
    // 앞선 이동이 아직 반영되지 않았으면 새로 옮기는 동안에도 이어서 확인합니다.
    let sent = document == draggedDocument ? unapplied : nil
    stop()
    guard let document else { return false }
    unapplied = sent
    let text = textAroundCursor
    draggedDocument = document
    drag = CursorDrag(
      at: point, before: text.before, after: text.after,
      previous: previous?.document == document ? previous?.drag : nil, lineWidth: lineWidth, fontSize: fontSize)
    previous = nil
    return true
  }

  public func move(to point: CGPoint, at time: TimeInterval) {
    drag?.move(to: point, at: time)
    if timer == nil { step() }
  }

  /// 입력창의 글이나 커서가 바뀌었다고 앱이 알리면 부릅니다.
  public func textDidChange() {
    if afterMove != nil { return continueWaiting() }
    checkSentMoves()
    guard timer != nil, let last = textBeforeMove else { return }
    if textAroundCursor != last {
      step()
    } else if drag?.looksForLine == true {
      // 글의 처음이나 끝이면 바뀌는 것이 없습니다. Safari는 앞뒤 글이 바뀌기 전에도 한 번 알려서 잠시 더 기다립니다.
      wait(0.04)
    }
  }

  /// 손가락을 뗀 뒤에도 남은 거리는 마저 옮깁니다. 다른 키를 누르면 불러서 버립니다.
  public func stop() {
    timer?.invalidate()
    timer = nil
    if let drag, let draggedDocument { previous = (draggedDocument, drag) }
    drag = nil
    textBeforeMove = nil
    unapplied = nil
    afterMove = nil
  }

  /// 남은 거리는 버리고, 이미 보낸 이동이 입력창에 반영된 뒤 `action`을 부릅니다. 기다릴 이동이 없으면 바로 부릅니다.
  /// 그 전에 `stop()`을 부르거나 입력창이 바뀌면 `action`을 버립니다.
  public func stop(then action: @escaping () -> Void) {
    checkSentMoves()
    var sent = unapplied
    stop()
    guard sent?.isOverdue == false else { return action() }
    unapplied = sent
    afterMove = action
    wait(0.05)
  }

  /// 앱이 알려 주지 않아도 이어 가도록 타이머로도 확인합니다.
  private func continueWaiting() {
    guard document() == draggedDocument else { return stop() }
    checkSentMoves()
    if unapplied?.isOverdue == false { return wait(0.05) }
    let action = afterMove
    stop()
    action?()
  }

  private func checkSentMoves() {
    let text = textAroundCursor
    if unapplied?.isApplied(before: text.before, after: text.after) == true { unapplied = nil }
  }

  /// 키보드가 닫힐 때 불러서 앞서 알게 된 글도 지웁니다.
  public func reset() {
    stop()
    previous = nil
  }

  private var textAroundCursor: (before: String, after: String) {
    let proxy = proxy()
    return (proxy.documentContextBeforeInput ?? "", proxy.documentContextAfterInput ?? "")
  }

  private func step() {
    if afterMove != nil { return continueWaiting() }
    timer?.invalidate()
    timer = nil
    guard let document = document(), document == draggedDocument else { return stop() }
    checkSentMoves()
    let text = textAroundCursor
    guard let offset = drag?.step(before: text.before, after: text.after), let drag else { return }
    guard offset != 0 else { return }
    textBeforeMove = text
    if unapplied?.isAbandoned != false { unapplied = SentMoves(from: drag, text: text) }
    unapplied?.add(offset)
    proxy().adjustTextPosition(byCharacterOffset: offset)
    // 바뀐 것이 없거나 앱이 알려 주지 않아도 멈추지 않습니다.
    wait(0.1)
  }

  private func wait(_ seconds: TimeInterval) {
    timer?.invalidate()
    let timer = Timer(timeInterval: seconds, repeats: false) { [weak self] _ in
      MainActor.assumeIsolated { self?.step() }
    }
    RunLoop.main.add(timer, forMode: .common)
    self.timer = timer
  }
}

/// 입력창에 보낸 이동이 모두 반영됐는지 확인합니다.
///
/// 앱이 보여 주는 앞뒤 글은 문서의 일부라 그것만으로는 문서의 끝이나 커서 자리를 알 수 없습니다. 보낸 이동을 차례로 따라가며
/// 몇 개가 반영돼 커서가 어디에 있을 수 있는지를 모두 남기고, 앞뒤 글이 바뀔 때마다 맞지 않는 것을 뺍니다. 남은 것이 모두
/// 마지막 이동까지 반영된 것일 때만 끝난 것으로 봅니다.
struct SentMoves {
  /// 보내기 전에 알던 글과 커서입니다.
  private let start: CursorDrag
  /// 단위가 다른 거리를 섞지 않도록 앱이 이동을 세는 단위마다 따로 따라갑니다. `start.unit`은 0.1초 안에 답이 없을 때도 정해져
  /// 느린 앱에서는 틀릴 수 있으므로 믿지 않습니다. 이동이 하나씩 바로 반영되면 쓰지 않아 필요할 때 만듭니다.
  private lazy var tracks = [Track(start, unit: .utf16), Track(start, unit: .character)]
  /// 마지막으로 보인 앞뒤 글입니다. 비어 보인 때는 남기지 않습니다.
  private var text: (before: String, after: String)
  /// 이동이 반영되는 동안 앞뒤 글이 잠시 비어 보입니다.
  private var isHidden = false
  private var offsets: [Int] = []
  /// 앞에서부터 이만큼은 0.3초가 지나 무시된 것으로 보는 이동입니다. 더 기다리지는 않지만 늦게 반영될 수는 있습니다.
  private var ignored = 0
  /// 마지막으로 보냈거나 앞뒤 글이 바뀐 때입니다.
  private var lastChange = ProcessInfo.processInfo.systemUptime

  init(from start: CursorDrag, text: (before: String, after: String)) {
    self.start = start
    self.text = text
  }

  mutating func add(_ offset: Int) {
    if isOverdue { ignored = offsets.count }
    offsets.append(offset)
    lastChange = ProcessInfo.processInfo.systemUptime
  }

  mutating func isApplied(before left: String, after right: String) -> Bool {
    let wasHidden = isHidden
    isHidden = left.isEmpty && right.isEmpty && !(text.before.isEmpty && text.after.isEmpty)
    if isHidden { return false }
    let isChanged = text != (left, right)
    if isChanged || wasHidden { lastChange = ProcessInfo.processInfo.systemUptime }
    // 비었던 글이 그대로 돌아온 것은 이동이 반영된 것이 아닙니다.
    guard isChanged else { return false }
    text = (left, right)
    ignored = 0
    // 하나만 보냈으면 자리를 찾지 않아도 됩니다.
    if offsets.count == 1 { return true }
    // 앞뒤 글이 바뀌었으면 하나 이상 반영됐습니다. 몇 개가 한꺼번에 반영됐는지는 모르므로 모두 남깁니다.
    let before = tracks
    for index in tracks.indices { tracks[index].follow(offsets, showing: Array(left), Array(right)) }
    if tracks.allSatisfy(\.places.isEmpty) {
      // 앱이 글을 바꿔 어디에도 맞지 않으면 글로는 가리지 않습니다.
      tracks = before
      for index in tracks.indices { tracks[index].follow(offsets) }
    }
    return tracks.allSatisfy { $0.places.keys.allSatisfy { $0 == offsets.count } }
  }

  private var elapsed: TimeInterval { ProcessInfo.processInfo.systemUptime - lastChange }

  /// 다음 이동부터 새로 셉니다. 느린 앱이라도 더는 반영되지 않을 만큼 지났거나, 아는 글로는 이미 모두 반영됐습니다.
  var isAbandoned: Bool {
    mutating get {
      let places = tracks.flatMap(\.knownPlaces.keys)
      return elapsed >= 2 || (elapsed >= 0.3 && !isHidden && !places.isEmpty && places.allSatisfy { $0 == offsets.count })
    }
  }

  /// 더 기다려도 바뀌지 않을 이동입니다. 반드시 움직여야 하는 이동이 남았을 수 있으면 느린 앱으로 보고 더 기다립니다.
  var isOverdue: Bool {
    mutating get { elapsed >= 2 || (elapsed >= 0.3 && !isHidden && !mustMove) }
  }

  /// 남은 이동 가운데 아는 글 안에서 움직이는 것이 있을 수 있습니다. 지금 보이는 글이 모두 아는 글이면, 똑같이 보이는 모르는 글에
  /// 있을 수도 있다는 것만으로는 오래 기다리지 않습니다.
  var mustMove: Bool {
    mutating get {
      let isKnown = tracks.contains { !$0.knownPlaces.isEmpty }
      return tracks.contains { $0.mustMove(by: offsets, from: isKnown ? $0.knownPlaces : $0.places, ignoring: ignored) }
    }
  }
}

/// 앱이 이동을 세는 단위 하나로, 보낸 이동을 따라 커서가 있을 수 있는 자리를 찾습니다.
private struct Track {
  /// 반영된 이동의 수마다 커서가 있을 수 있는 자리입니다. 자리는 아는 글의 처음에서 `unit`으로 센 거리입니다.
  typealias Places = [Int: Set<Int>]
  private(set) var places: Places
  /// `places` 가운데 보이는 글이 모두 아는 글에 들어가는 자리입니다.
  private(set) var knownPlaces: Places
  /// 마지막으로 보인 앞뒤 글의 길이입니다.
  private var shown = (before: 0, after: 0)
  private let unit: CursorDrag.Unit
  /// 아는 글을 `unit`마다 한 칸으로 나눈 것입니다.
  private let known: [Character]
  /// UTF-16으로 셀 때 이모지처럼 여러 칸을 차지하는 글자의 가운데입니다.
  private let middles: Set<Int>

  init(_ start: CursorDrag, unit: CursorDrag.Unit) {
    self.unit = unit
    known = Self.split(start.text, by: unit)
    places = [0: [Self.split(Array(start.text[..<start.cursor]), by: unit).count]]
    knownPlaces = places
    var (middles, end): (Set<Int>, Int) = ([], 0)
    for character in unit == .utf16 ? start.text : [] {
      let next = end + character.utf16.count
      if next > end + 1 { middles.formUnion((end + 1)..<next) }
      end = next
    }
    self.middles = middles
  }

  /// UTF-16 반쪽은 글자로 만들 수 없어 쓰지 않는 문자로 바꿉니다. 앱이 보여 준 반쪽은 어느 것인지 몰라 무엇과도 맞습니다.
  private static func split(_ text: [Character], by unit: CursorDrag.Unit) -> [Character] {
    guard unit == .utf16 else { return text }
    return text.flatMap(\.utf16).map { unit in
      unit == 0xFFFD
        ? CursorDrag.unknown : Character(Unicode.Scalar(unit) ?? Unicode.Scalar(0xF0000 + UInt32(unit)) ?? "\u{FFFD}")
    }
  }

  /// `places` 가운데 한 곳에서 `offset`만큼 옮긴 커서가 있을 수 있는 자리입니다.
  ///
  /// 아는 글을 넘는 이동은 앱에 따라 그대로 옮기거나, 글의 끝에서 멈추거나, 무시합니다. 글이 어디에서 끝나는지는 모르므로 그 사이를
  /// 모두 남깁니다. 이미 넘어간 커서가 아는 글 쪽으로 돌아오는 것은 막히지 않습니다.
  private func move(_ places: Set<Int>, by offset: Int) -> Set<Int> {
    let isForward = offset > 0
    let edge = isForward ? known.count : 0
    var moved: Set<Int> = []
    var passed: [Int] = []
    for place in places {
      let target = place + offset
      moved.insert(target)
      if isForward ? target > known.count : target < 0 {
        moved.insert(place)
        passed.append(place)
      } else if middles.contains(target) {
        // 이모지 가운데로 가는 이동은 앱이 되돌릴 수 있습니다.
        moved.insert(place)
      }
    }
    // 겹치는 사이는 한 번만 셉니다.
    var end = edge
    for place in passed.sorted(by: isForward ? (<) : (>)) {
      let next = isForward ? max(end, place) : min(end, place)
      moved.formUnion(stride(from: next, through: place + offset, by: isForward ? 1 : -1))
      end = place + offset
    }
    return moved
  }

  /// 이동이 하나 이상 더 반영됐을 때 커서가 있을 수 있는 모든 자리를 남깁니다.
  mutating func follow(_ offsets: [Int]) {
    var (reached, last): (Places, Set<Int>) = ([:], [])
    for (index, offset) in offsets.enumerated() {
      last = move(last.union(places[index] ?? []), by: offset)
      if !last.isEmpty { reached[index + 1] = last }
    }
    places = reached
    knownPlaces = [:]
    shown = (0, 0)
  }

  /// 그 가운데 앞뒤 글이 이렇게 보일 수 있는 자리만 남깁니다.
  mutating func follow(_ offsets: [Int], showing before: [Character], _ after: [Character]) {
    follow(offsets)
    let (head, tail) = (Self.split(before, by: unit), Self.split(after, by: unit))
    func filter(_ isIncluded: (Int) -> Bool) -> Places {
      places.compactMapValues { all in
        let places = all.filter(isIncluded)
        return places.isEmpty ? nil : places
      }
    }
    places = filter { place in
      // 아는 글을 넘어간 자리에서는 넘어간 만큼을 빼고 맞춰 봅니다.
      if place > known.count {
        return CursorDrag.matches(head.dropLast(place - known.count).reversed(), known.reversed())
      }
      if place < 0 { return CursorDrag.matches(tail.dropFirst(-place), known) }
      return CursorDrag.agrees(head, tail, at: place, in: known)
    }
    shown = (head.count, tail.count)
    knownPlaces = filter { $0 >= head.count && $0 + tail.count <= known.count }
  }

  /// `places`에서 남은 이동을 따라갈 때 아는 글 안으로 가는 이동이 있는지 봅니다. 앞의 `ignored`개는 무시된 것으로 봅니다.
  func mustMove(by offsets: [Int], from places: Places, ignoring ignored: Int) -> Bool {
    places.contains { count, all in
      all.contains { place in
        // 그 자리에서 지금 보이는 글도 아는 글입니다.
        let text = min(0, place - shown.before)...max(known.count, place + shown.after)
        var last: Set<Int> = [place]
        return offsets.dropFirst(max(count, ignored)).contains { offset in
          if last.contains(where: { text.contains($0 + offset) }) { return true }
          last = move(last, by: offset)
          return false
        }
      }
    }
  }
}
