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
  private var timer: Timer?
  private(set) var textBeforeMove: (before: String, after: String)?
  /// 앞선 이동에서 알게 된 글과 이동 단위입니다. 키보드가 닫히거나 입력창이 바뀌면 지웁니다.
  private var previous: (document: UUID, drag: CursorDrag)?

  public var isActive: Bool { drag != nil }

  public init(proxy: @escaping () -> UITextDocumentProxy, document: @escaping () -> UUID?) {
    self.proxy = proxy
    self.document = document
  }

  /// `lineWidth`와 `fontSize`는 입력창의 한 줄 폭과 글자 크기를 어림한 값입니다.
  public func start(at point: CGPoint, lineWidth: CGFloat, fontSize: CGFloat) -> Bool {
    stop()
    guard let document = document() else { return false }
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
    timer?.invalidate()
    timer = nil
    guard let document = document(), document == draggedDocument else { return stop() }
    let text = textAroundCursor
    guard let offset = drag?.step(before: text.before, after: text.after) else { return }
    guard offset != 0 else { return }
    textBeforeMove = text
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
