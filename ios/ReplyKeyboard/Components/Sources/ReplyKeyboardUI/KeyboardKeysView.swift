import SwiftUI
import UIKit

/// 자판을 아래쪽에 그리고, 터치를 키 입력으로 바꿉니다.
///
/// 키는 손가락을 뗄 때의 위치로 정하고, 다른 손가락이 닿으면 앞 손가락의 키를 먼저 입력합니다.
/// 화면을 바꿔 키보드 높이가 달라지면 터치 좌표가 한 프레임쯤 이전 화면 기준으로 들어옵니다. 그 사이에 닿은
/// 손가락은 그 뒤에 움직이거나 뗄 때의 좌표로, 그 전에 닿은 손가락은 높이가 바뀌기 전에 고른 키로 정합니다.
public final class KeyboardKeysView: UIView {
  /// 두 번째 값은 삭제를 누르고 있는 동안 반복한 횟수입니다. 처음 누를 때와 다른 키는 0입니다.
  public var onKey: (KeyboardKey, Int) -> Void = { _, _ in }
  /// 키에 손가락이 닿거나, 이모지를 고르거나, 삭제가 반복될 때 부릅니다. 컨트롤러가 클릭음을 냅니다.
  public var onClick: () -> Void = {}
  /// 스페이스를 길게 눌러 커서를 옮기기 시작할 때 손가락 위치로 부릅니다. 지금 옮길 수 없으면 false를 돌려줍니다.
  public var onCursorStart: (CGPoint) -> Bool = { _ in false }
  /// 커서를 옮기는 손가락의 위치와 시각입니다.
  public var onCursorMove: (CGPoint, TimeInterval) -> Void = { _, _ in }
  /// 손가락을 떼는 것 말고 다른 이유로 커서 이동을 끝낼 때 부릅니다. 아직 옮기지 못한 거리도 버려야 합니다.
  public var onCursorCancel: () -> Void = {}
  /// 커서 이동을 시작할 때 짧게 진동합니다. 전체 접근을 허용하지 않은 키보드에서는 iOS가 진동을 막습니다.
  public var allowsHaptics = false
  public var page = KeyboardPage.korean {
    didSet {
      guard page != oldValue else { return }
      setNeedsLayout()
      if page == .emoji || oldValue == .emoji { switchEmoji() }
    }
  }
  public var shifted = false {
    didSet {
      guard shifted != oldValue else { return }
      updateLayout()
      setNeedsLayout()
    }
  }
  /// 시스템이 지구본을 보여 주지 않는 기종에서만 켭니다.
  public var showsGlobe = false { didSet { if showsGlobe != oldValue { setNeedsLayout() } } }
  /// 자판 안 지구본 자리에 놓이는 버튼입니다. 컨트롤러가 시스템의 키보드 전환 동작을 연결합니다.
  public let globe = UIButton()
  /// Shift를 누른 채 다른 키를 치는 중인지 나타냅니다.
  public private(set) var holdsShift = false

  public var keysHeight: CGFloat { screen.height }

  private struct Press {
    /// 손가락을 뗐지만 앞 손가락의 키가 정해지지 않아 기다리는 동안에는 nil입니다.
    var touch: ObjectIdentifier?
    var start = CGPoint.zero
    /// 손가락이 마지막으로 있던 자리입니다.
    var point = CGPoint.zero
    /// 손가락이 닿았을 때의 자판입니다.
    let page: KeyboardPage
    /// 새 화면 기준의 좌표로 키를 정했는지 나타냅니다.
    var settled: Bool
    var key: KeyboardKey?
    var sent = false
  }

  private let host = UIHostingController(rootView: AnyView(EmptyView()))
  private var layout = KeyLayout(page: .korean, shifted: false, screen: .init())
  /// 누른 순서대로 담습니다.
  private var presses: [Press] = []
  private var typedWithShift = false
  /// 삭제를 시작한 뒤 아직 삭제 영역을 벗어나거나 끝나지 않은 터치입니다.
  private var deletingTouches: Set<ObjectIdentifier> = []
  private var repeatTimer: Timer?
  /// 스페이스를 길게 눌러 커서를 옮기고 있는 터치입니다.
  private var cursorTouch: ObjectIdentifier?
  /// 스페이스를 누른 뒤 커서 이동을 시작하려고 기다리는 터치와 타이머입니다.
  private(set) var cursorWait: (touch: ObjectIdentifier, timer: Timer)?
  lazy var cursorHaptic = makeCursorHaptic()
  /// 손가락을 뗐지만 아직 누른 모습으로 보여 주는 키입니다. 짧게 눌러도 어떤 키를 눌렀는지 보입니다.
  private var released: Set<KeyboardKey> = []
  private var releaseTimer: Timer?
  /// 누른 모습으로 그리는 키입니다.
  var shownKeys: Set<KeyboardKey> { released.union(presses.compactMap(\.key)) }
  /// 이모지 패널을 여는 동안에만 있습니다.
  private(set) var emojiGrid: EmojiGridView?
  private var resizedAt: TimeInterval = 0
  private var grownHeight: CGFloat = 0
  private var size = CGSize.zero

  private var compact: Bool { traitCollection.verticalSizeClass == .compact }
  private var screen: KeyLayout.Screen {
    KeyLayout.Screen(
      width: bounds.inset(by: safeAreaInsets).width, compact: compact, globe: showsGlobe,
      scale: max(1, traitCollection.displayScale))
  }
  private var keysFrame: CGRect {
    let area = bounds.inset(by: safeAreaInsets)
    return CGRect(x: area.minX, y: area.maxY - keysHeight, width: area.width, height: keysHeight)
  }

  public override init(frame: CGRect) {
    super.init(frame: frame)
    isMultipleTouchEnabled = true
    // 시스템은 확장의 완전히 투명한 곳에 닿은 터치를 넘기지 않습니다. 키 사이도 눌리도록 보이지 않는 색을 깝니다.
    backgroundColor = UIColor(white: 0, alpha: 0.001)
    host.view.backgroundColor = .clear
    host.view.isUserInteractionEnabled = false
    globe.accessibilityLabel = KeyboardKey.nextKeyboard.name
    addSubview(host.view)
    addSubview(globe)
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) { nil }

  public override func layoutSubviews() {
    super.layoutSubviews()
    if size != bounds.size {
      // 화면을 돌리면 손가락 위치의 기준이 달라집니다.
      if size.width != bounds.width { stopMovingCursor() }
      grownHeight = bounds.height - size.height
      size = bounds.size
      resizedAt = ProcessInfo.processInfo.systemUptime
    }
    let frame = keysFrame
    updateLayout()
    host.view.frame = frame
    emojiGrid?.compact = compact
    let gap = EmojiGridView.topGap(compact: compact)
    emojiGrid?.frame = CGRect(
      x: frame.minX, y: frame.minY + gap, width: frame.width, height: layout.touchTop - gap)
    let keys = layout.rows.flatMap { $0 }
    globe.isHidden = !showsGlobe
    if let key = keys.first(where: { $0.id == .nextKeyboard }) {
      globe.frame = key.frame.offsetBy(dx: frame.minX, dy: frame.minY)
    }
    let elements: [Any] = keys.map { key in
      key.id == .nextKeyboard ? globe : element(key, offset: frame.origin)
    }
    accessibilityElements = (emojiGrid.map { [$0] } ?? []) + elements
    draw()
  }

  private func updateLayout() {
    layout = KeyLayout(page: page, shifted: shifted, screen: screen)
  }

  private func draw() {
    host.rootView = AnyView(
      KoreanKeys(
        page: page, shifted: shifted, layout: layout,
        pressed: shownKeys, category: emojiGrid?.category ?? .people,
        movesCursor: cursorTouch != nil
      ).ignoresSafeArea())
  }

  /// 자판과 이모지 패널은 배치가 달라, 누르고 있던 키와 삭제 반복을 이어 가지 않습니다.
  private func switchEmoji() {
    emojiGrid?.cancelPressed()
    emojiGrid?.removeFromSuperview()
    emojiGrid = nil
    if page == .emoji {
      let grid = EmojiGridView()
      grid.onEmoji = { [weak self] in self?.enqueue($0) }
      grid.onCategory = { [weak self] _ in self?.setNeedsLayout() }
      addSubview(grid)
      emojiGrid = grid
    }
    updateLayout()
    cancelPresses()
    UIAccessibility.post(notification: .layoutChanged, argument: nil)
  }

  // MARK: 터치

  /// 자판 위쪽은 툴바가 받게 둡니다. 키보드가 막 커졌으면 이전 좌표로 자판이던 곳까지 받아 뗄 때 키를 정합니다.
  public override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
    let settled = isSettled(event?.timestamp ?? ProcessInfo.processInfo.systemUptime)
    let top = keysFrame.minY - (settled ? 0 : max(0, grownHeight))
    guard point.y >= top else { return nil }
    return settled ? super.hitTest(point, with: event) : self
  }

  public override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
    // 커서를 옮기는 동안 닿은 다른 손가락은 입력하지 않습니다.
    guard cursorTouch == nil else { return }
    cursorWait?.timer.invalidate()
    released = []
    for touch in touches.sorted(by: { $0.timestamp < $1.timestamp }) {
      let settled = isSettled(touch.timestamp)
      let key = key(at: touch)
      guard key != nil || !settled else { continue }
      if key != nil {
        onClick()
        emojiGrid?.sendPressed()
      }
      presses.append(
        Press(
          touch: ObjectIdentifier(touch), start: touch.location(in: self),
          point: touch.location(in: self), page: page, settled: settled, key: key))
      sendWaitingKeys()
      if key == .space { waitForCursor(ObjectIdentifier(touch)) }
      // 이 손가락이나 앞 손가락의 좌표가 확실하지 않으면 바로 동작하는 키도 뗄 때 정합니다.
      if let key, key.actsOnTouchDown, presses.allSatisfy(\.settled),
        let index = index(of: touch), !presses[index].sent
      {
        presses[index].sent = true
        start(key, touch: ObjectIdentifier(touch))
      }
    }
    draw()
  }

  public override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) {
    var changed = false
    for touch in touches {
      if ObjectIdentifier(touch) == cursorTouch {
        onCursorMove(touch.location(in: self), touch.timestamp)
        continue
      }
      guard let index = index(of: touch) else { continue }
      presses[index].point = touch.location(in: self)
      let press = presses[index]
      // 한 번이라도 15pt 넘게 움직이면 제자리로 돌아와도 커서를 옮기지 않고 띄어 씁니다.
      if let wait = cursorWait, wait.touch == press.touch,
        hypot(press.point.x - press.start.x, press.point.y - press.start.y) > 15
      {
        wait.timer.invalidate()
      }
      if swipesEmoji(press, touch) {
        presses.remove(at: index)
        changed = true
        continue
      }
      let key = key(of: press, at: touch)
      if press.sent {
        if press.key == .delete, key != .delete { finishDeleting(ObjectIdentifier(touch)) }
        continue
      }
      presses[index].key = key
      presses[index].settled = press.settled || isSettled(touch.timestamp)
      changed = changed || key != press.key || presses[index].settled != press.settled
    }
    guard changed else { return }
    sendWaitingKeys()
    draw()
  }

  public override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
    for touch in touches {
      if ObjectIdentifier(touch) == cursorTouch {
        onCursorMove(touch.location(in: self), touch.timestamp)
        cursorTouch = nil
        continue
      }
      guard let index = index(of: touch) else { continue }
      if presses[index].sent {
        if let key = presses[index].key { showReleased(key) }
        finish(presses.remove(at: index))
      } else if swipesEmoji(presses[index], touch) {
        presses.remove(at: index)
        sendWaitingKeys()
      } else {
        let key = key(of: presses[index], at: touch)
        if let key { showReleased(key) }
        presses[index].key = key
        presses[index].settled = true
        presses[index].touch = nil
        sendWaitingKeys()
      }
    }
    draw()
  }

  /// iOS 기본 자판처럼 손가락을 뗀 뒤 0.05초쯤 더 보여 줍니다. 입력은 기다리지 않고, 다른 키를 누르면 바로 지웁니다.
  private func showReleased(_ key: KeyboardKey) {
    released.insert(key)
    releaseTimer?.invalidate()
    let timer = Timer(timeInterval: 0.05, repeats: false) { [weak self] _ in
      self?.released = []
      self?.draw()
    }
    RunLoop.main.add(timer, forMode: .common)
    releaseTimer = timer
  }

  public override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
    for touch in touches {
      if ObjectIdentifier(touch) == cursorTouch { stopMovingCursor() }
      guard let index = index(of: touch) else { continue }
      let press = presses.remove(at: index)
      if press.sent { finish(press) }
    }
    sendWaitingKeys()
    draw()
  }

  private func index(of touch: UITouch) -> Int? {
    presses.firstIndex { $0.touch == ObjectIdentifier(touch) }
  }

  private func key(at touch: UITouch, held: KeyboardKey? = nil) -> KeyboardKey? {
    let point = touch.location(in: self)
    let place = CGPoint(x: point.x - keysFrame.minX, y: point.y - keysFrame.minY)
    if let key = layout.key(at: place, held: held) { return key }
    // 이모지는 보통 목록이 직접 받습니다. 키보드 높이가 막 바뀌어 자판이 대신 받은 터치만 여기로 옵니다.
    guard let grid = emojiGrid, grid.frame.contains(point) else { return nil }
    return grid.emoji(at: grid.convert(point, from: self)).map(KeyboardKey.character)
  }

  /// 목록 대신 받은 터치로 이모지를 넘기려 했으면 손을 뗀 자리의 이모지를 넣지 않습니다.
  private func swipesEmoji(_ press: Press, _ touch: UITouch) -> Bool {
    let point = touch.location(in: self)
    return !press.sent && emojiGrid?.frame.contains(point) == true
      && abs(point.x - press.start.x) > 10
  }

  private func key(of press: Press, at touch: UITouch) -> KeyboardKey? {
    // 누르고 있는 동안 앞 손가락의 키가 자판을 바꿨으면 처음 누른 자판의 키를 지킵니다.
    if !press.sent, press.page != page { return press.key }
    if press.settled, !isSettled(touch.timestamp) { return press.key }
    // 좌표가 확실할 때 누른 키만 지킵니다.
    let key = key(at: touch, held: press.settled ? press.key : nil)
    // iOS 기본 자판처럼 글자를 누른 채 기능 키로 옮겨도 기능은 실행하지 않고 마지막 글자를 남깁니다.
    if press.settled, !press.sent, key?.isSpecial == true { return press.key }
    return key
  }

  /// 크기가 바뀐 뒤 화면이 세 번 그려질 시간이 지났으면 좌표가 새 화면 기준이라고 봅니다.
  private func isSettled(_ time: TimeInterval) -> Bool { time - resizedAt > 0.05 }

  /// 뗀 키와 다음 손가락이 닿은 키를 누른 순서대로 입력합니다. 빠르게 번갈아 칠 때 순서가 바뀌지 않습니다.
  /// 좌표가 확실하지 않은 키를 만나면 그 키가 정해질 때까지 뒤의 키도 기다립니다.
  private func sendWaitingKeys() {
    while let index = presses.firstIndex(where: { !$0.sent }), presses[index].settled {
      // 좌표가 확정된 삭제는 누른 채 반복하고, Shift는 누른 동안 쌍자음을 유지합니다. 뗄 때 끝낼 수 있도록 터치를 남깁니다.
      if let key = presses[index].key, key == .delete || key == .shift,
        let touch = presses[index].touch
      {
        presses[index].sent = true
        start(key, touch: touch)
        continue
      }
      guard presses[index].touch == nil || index < presses.count - 1 else { break }
      if let key = presses.remove(at: index).key { send(key) }
    }
  }

  /// 이모지 칸에서 고른 이모지도 앞서 누른 키가 정해진 뒤에 입력합니다.
  private func enqueue(_ emoji: Character) {
    onClick()
    presses.append(Press(touch: nil, page: page, settled: true, key: .character(emoji)))
    sendWaitingKeys()
  }

  private func send(_ key: KeyboardKey) {
    if holdsShift { typedWithShift = true }
    perform(key)
  }

  /// 카테고리는 목록만 옮기고, 나머지는 컨트롤러에 전달합니다.
  private func perform(_ key: KeyboardKey) {
    if case .category(let category) = key {
      emojiGrid?.show(category)
      return
    }
    let (oldPage, wasShifted, oldRows) = (page, shifted, layout.rows)
    onKey(key, 0)
    guard shifted != wasShifted, page == oldPage else { return }
    // Shift가 켜지거나 풀리면, 이미 닿았거나 기다리던 손가락의 키도 바뀐 자판의 같은 자리로 맞춥니다.
    let changed = zip(oldRows.joined(), layout.rows.joined())
    for index in presses.indices where !presses[index].sent {
      guard let key = presses[index].key else { continue }
      presses[index].key = changed.first { $0.0.id == key }?.1.id ?? key
    }
  }

  private func start(_ key: KeyboardKey, touch: ObjectIdentifier) {
    if key == .shift {
      holdsShift = true
      typedWithShift = false
    }
    let startsRepeating = key == .delete && deletingTouches.isEmpty
    if key == .delete { deletingTouches.insert(touch) }
    perform(key)
    if startsRepeating, deletingTouches.contains(touch) { repeatDelete(1, after: 0.47) }
  }

  private func finish(_ press: Press) {
    if press.key == .delete, let touch = press.touch { finishDeleting(touch) }
    if press.key == .shift {
      holdsShift = false
      if typedWithShift, shifted { onKey(.shift, 0) }
    }
  }

  /// 한 글자씩 지우는 반복 횟수입니다. 그다음부터는 두 단어씩 지웁니다.
  public static let characterRepeats = 20

  // 간격과 횟수는 iOS 27 기본 자판에서 잰 값입니다. 처음 지운 뒤 약 0.5초부터 0.1초마다 한 글자씩,
  // 그다음에는 0.35초마다 두 단어씩 지웁니다.
  private func repeatDelete(_ count: Int, after delay: TimeInterval) {
    guard !deletingTouches.isEmpty else { return }
    repeatTimer?.invalidate()
    let timer = Timer(timeInterval: delay, repeats: false) { [weak self] _ in
      guard let self, !self.deletingTouches.isEmpty else { return }
      self.onClick()
      self.onKey(.delete, count)
      self.repeatDelete(count + 1, after: count > Self.characterRepeats ? 0.35 : 0.1)
    }
    RunLoop.main.add(timer, forMode: .common)
    repeatTimer = timer
  }

  private func stopRepeating() {
    repeatTimer?.invalidate()
    repeatTimer = nil
  }

  private func finishDeleting(_ touch: ObjectIdentifier) {
    if deletingTouches.remove(touch) != nil, deletingTouches.isEmpty { stopRepeating() }
  }

  // MARK: 커서 이동

  // 시간과 거리는 iOS 27 기본 자판에서 잰 값입니다. 그 전에 15pt 넘게 움직이면 커서를 옮기지 않고 띄어 씁니다.
  private func waitForCursor(_ touch: ObjectIdentifier) {
    let timer = Timer(timeInterval: 0.37, repeats: false) { [weak self] _ in
      self?.startMovingCursor(touch)
    }
    RunLoop.main.add(timer, forMode: .common)
    cursorWait = (touch, timer)
    if allowsHaptics { cursorHaptic.prepare() }
  }

  private func makeCursorHaptic() -> UIImpactFeedbackGenerator {
    if #available(iOS 17.5, *) { return UIImpactFeedbackGenerator(style: .light, view: self) }
    return UIImpactFeedbackGenerator(style: .light)
  }

  /// 스페이스만 누르고 있을 때 시작합니다. 누르던 스페이스는 지워 손을 떼도 띄어 쓰지 않습니다.
  private func startMovingCursor(_ touch: ObjectIdentifier) {
    guard presses.count == 1, let press = presses.first, press.touch == touch,
      press.key == .space, press.settled,
      onCursorStart(press.point)
    else { return }
    presses = []
    cursorTouch = touch
    if allowsHaptics { cursorHaptic.impactOccurred() }
    draw()
  }

  /// 손가락을 떼지 않았어도 커서 이동을 끝냅니다. 그 손가락은 뗄 때까지 아무것도 입력하지 않습니다.
  public func stopMovingCursor() {
    cursorWait?.timer.invalidate()
    onCursorCancel()
    guard cursorTouch != nil else { return }
    cursorTouch = nil
    draw()
  }

  /// 화면이 바뀌거나 키보드가 닫힐 때 누르고 있던 키를 모두 놓습니다.
  public func cancelPresses() {
    stopRepeating()
    stopMovingCursor()
    emojiGrid?.cancelPressed()
    deletingTouches = []
    presses = []
    released = []
    // 누른 채 글자를 친 Shift는 손을 뗀 것처럼 함께 풉니다.
    let releasesShift = holdsShift && typedWithShift && shifted
    holdsShift = false
    if releasesShift { onKey(.shift, 0) }
    draw()
  }

  // MARK: 손쉬운 사용

  private final class KeyElement: UIAccessibilityElement {
    var action: () -> Void = {}
    override func accessibilityActivate() -> Bool {
      action()
      return true
    }
  }

  private func element(_ key: KeyLayout.Item, offset: CGPoint) -> KeyElement {
    let element = KeyElement(accessibilityContainer: self)
    element.accessibilityLabel = key.id.name
    let selected =
      key.id == .shift ? shifted : key.id == emojiGrid.map { .category($0.category) }
    element.accessibilityTraits = selected ? [.keyboardKey, .selected] : .keyboardKey
    element.accessibilityFrameInContainerSpace = key.frame.offsetBy(dx: offset.x, dy: offset.y)
    element.action = { [weak self] in self?.perform(key.id) }
    return element
  }
}
