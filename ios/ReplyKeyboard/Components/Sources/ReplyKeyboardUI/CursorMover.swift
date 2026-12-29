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
    let sent = unapplied
    stop()
    guard let sent, !sent.isOverdue else { return action() }
    unapplied = sent
    afterMove = action
    wait(0.05)
  }

  /// 앱이 알려 주지 않아도 이어 가도록 타이머로도 확인합니다.
  private func continueWaiting() {
    guard document() == draggedDocument else { return stop() }
    checkSentMoves()
    if let unapplied, !unapplied.isOverdue { return wait(0.05) }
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
    guard let offset = drag?.step(before: text.before, after: text.after) else { return }
    guard offset != 0 else { return }
    textBeforeMove = text
    if unapplied?.isOverdue != false { unapplied = SentMoves(before: text.before, after: text.after) }
    unapplied?.add(offset, before: text.before, after: text.after)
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

/// 입력창에 보낸 이동이 모두 반영됐는지 앞뒤 글로 확인합니다.
///
/// 이동은 보낸 순서대로 반영되므로 앞에서부터 몇 개가 확실히 반영됐는지만 셉니다. 구분할 수 없으면 적은 쪽으로 봅니다.
private struct SentMoves {
  /// 보내기 전의 앞뒤 글입니다.
  private let before: String
  private let after: String
  /// 마지막으로 본 앞뒤 글입니다.
  private var seen: (before: String, after: String)
  /// 글의 처음이나 끝을 넘는 이동은 앱이 무시할 수 있습니다.
  private var moves: [(offset: Int, canBeIgnored: Bool)] = []
  /// 보낸 이동이 모두 반영됐을 때 커서가 있을 수 있는 자리입니다. 보내기 전 커서에서의 거리로 셉니다.
  private var places: Set<Int> = [0]
  /// 확실히 반영된 이동의 수입니다.
  private var applied = 0
  /// 마지막으로 보냈거나 앞뒤 글이 바뀐 때입니다.
  private var lastChange = ProcessInfo.processInfo.systemUptime

  init(before: String, after: String) {
    self.before = before
    self.after = after
    seen = (before, after)
  }

  /// 앞뒤 글은 보내는 때의 것입니다.
  mutating func add(_ offset: Int, before: String, after: String) {
    // 앞선 이동이 아직 보이지 않으면 그것까지 더한 자리로 봅니다.
    let isUnseen = (before, after) == (self.before, self.after) || (before.isEmpty && after.isEmpty)
    let canBeIgnored =
      isUnseen
      ? places.allSatisfy { isOutside($0 + offset) }
      : offset < 0 ? -offset > before.utf16.count : offset > after.utf16.count
    moves.append((offset, canBeIgnored))
    places = move(places, by: offset, canBeIgnored)
    lastChange = ProcessInfo.processInfo.systemUptime
  }

  private func isOutside(_ place: Int) -> Bool {
    -place > before.utf16.count || place > after.utf16.count
  }

  /// 무시될 수 있는 이동은 옮긴 자리와 그대로인 자리를 모두 남깁니다.
  private func move(_ places: Set<Int>, by offset: Int, _ canBeIgnored: Bool) -> Set<Int> {
    let moved = Set(places.map { $0 + offset })
    return moved.union(places.filter { canBeIgnored || isOutside($0 + offset) })
  }

  /// 이동이 반영되는 동안에는 앞뒤 글이 그대로이거나 잠시 비어 보입니다.
  mutating func isApplied(before left: String, after right: String) -> Bool {
    guard seen != (left, right) else { return false }
    seen = (left, right)
    if left.isEmpty && right.isEmpty { return false }
    lastChange = ProcessInfo.processInfo.systemUptime
    applied = appliedCount(before: left, after: right)
    return applied == moves.count
  }

  /// 앞뒤 글이 한 번 바뀌면 이동이 하나 이상 반영됐습니다. 여러 이동이 한꺼번에 반영될 수 있어 커서 자리로도 셉니다.
  /// 방향을 바꿔 같은 자리를 여러 번 지나면 가장 앞선 이동까지만 반영된 것으로 봅니다.
  private func appliedCount(before left: String, after right: String) -> Int {
    let next = min(applied + 1, moves.count)
    guard left + right == before + after else { return next }
    // 앱에 따라 UTF-16이나 보이는 글자로 셉니다.
    let seenPlaces = [left.utf16.count - before.utf16.count, left.count - before.count]
    var places: Set<Int> = [0]
    for (index, sent) in moves.enumerated() {
      places = move(places, by: sent.offset, sent.canBeIgnored)
      if index + 1 >= next, seenPlaces.contains(where: places.contains) { return index + 1 }
    }
    return next
  }

  /// 더 기다려도 바뀌지 않을 이동입니다. 반드시 움직여야 하는 이동이 남았을 수 있으면 느린 앱으로 보고 더 기다립니다.
  var isOverdue: Bool {
    let isMoving = seen.before.isEmpty && seen.after.isEmpty && !(before.isEmpty && after.isEmpty)
    let mustWait = isMoving || moves.dropFirst(applied).contains { !$0.canBeIgnored }
    return ProcessInfo.processInfo.systemUptime - lastChange >= (mustWait ? 2 : 0.3)
  }
}
