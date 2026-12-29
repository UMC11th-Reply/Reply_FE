import UIKit

/// 스페이스바를 길게 누른 손가락을 따라 커서가 갈 자리를 정합니다.
///
/// 기본 자판처럼 글 위에 점 하나를 두고 손가락만큼 상하좌우로 옮깁니다. 커서는 그 점에서 가장 가까운 줄의 가장 가까운
/// 글자에 놓습니다. 위아래로만 움직이면 점의 가로 위치는 바뀌지 않습니다.
///
/// 키보드 확장은 입력창의 글꼴과 폭을 알 수 없습니다. 앱이 알려 준 앞뒤 글을 사용자가 정한 본문 크기로 펼치고 화면 폭에 맞춰
/// 줄을 나눕니다. 입력창의 글자가 본문보다 크거나 작으면 한 줄에 들어가는 글자 수가 달라 위아래로 옮길 때 그만큼 어긋납니다.
struct CursorDrag {
  /// 앱이 이동 거리를 세는 단위입니다. 일반 입력창은 UTF-16으로, Safari 같은 웹 화면은 보이는 글자로 셉니다.
  enum Unit { case utf16, character }
  /// 이모지를 지나기 전까지는 단위를 모릅니다.
  private(set) var unit: Unit?

  /// 앱에 보낸 뒤 결과를 기다리는 이동입니다.
  private enum Move: Equatable {
    case to(Int)
    /// 아는 글의 처음이나 끝을 `units`만큼 넘어간 자리로 한 번에 갑니다.
    case beyond(forward: Bool, units: Int)
    /// 이모지를 지나면서 앱이 세는 단위를 알아봅니다. 보이는 글자로 세면 `character`에 닿고, UTF-16으로 세면 그보다 덜 가서
    /// `utf16`에 닿거나 그다음 이모지의 `inside`번째 단위에 섭니다.
    case probe(character: Int, utf16: Int, inside: Int)
  }

  /// 입력창에 보일 것으로 어림한 한 줄입니다. `x`는 `start`부터 줄 끝까지 글자 사이마다의 가로 위치입니다.
  private struct Row {
    var start: Int
    var x: [CGFloat] = [0]
    /// 폭을 넘쳐서 나뉘었고, 같은 문단이 다음 줄로 이어집니다.
    var wraps = false
    var width: CGFloat { x.last ?? 0 }

    func nearest(_ point: CGFloat) -> Int {
      // 나뉜 줄의 끝자리는 다음 줄의 첫 자리와 같습니다.
      let stops = wraps ? x.dropLast() : x[...]
      return start + (stops.indices.min { abs(x[$0] - point) < abs(x[$1] - point) } ?? 0)
    }
  }

  private let font: UIFont
  private let lineWidth: CGFloat
  /// 입력창의 줄 간격은 앱마다 글자 크기의 1.2~1.5배입니다(기본 입력창 1.2배, 메모 1.35배). 그 사이 값으로 어림합니다.
  let lineHeight: CGFloat
  /// 한글 한 글자의 폭입니다.
  private let letter: CGFloat
  /// 어림한 줄 끝에서 이어지는 줄로 넘어가기 전에 멈춰 있는 거리입니다.
  private var edge: CGFloat { 4 * letter }

  private var finger: CGPoint
  private var time: TimeInterval?

  /// 지금까지 앱이 알려 준 글과 그 안의 커서입니다. 건너뛰어서 아직 모르는 글자는 `unknown`으로 채웁니다.
  private var text: [Character] = []
  private var cursor = 0
  private var rows = [Row(start: 0)]
  /// 첫 문단을 중간부터 받아 줄이 어디에서 시작하는지 모를 때, 줄의 시작으로 삼은 글자입니다. 여기에서 앞뒤로 줄을 나눠 앞의 글을
  /// 더 알게 돼도 이미 나눈 줄은 그대로입니다. 첫 줄의 시작을 알면 nil입니다.
  private var anchor: Int?
  /// 아는 글의 처음과 끝이 실제 글의 처음과 끝입니다.
  private var startsText = false
  private var endsText = false
  /// 아는 글의 끝에서 앱이 뒤에 글이 없다고 알려 줬습니다. 줄의 끝이거나 글의 끝입니다.
  private var endsLine = false
  /// 넘어가려던 만큼은 글이 남아 있지 않아, 다음에는 한 칸만 넘어가 봅니다.
  private var isNearStart = false
  private var isNearEnd = false

  private var point = CGPoint.zero
  /// 점의 가로 위치가 `anchor`를 기준으로 잰 값입니다. 줄의 시작을 알게 되면 커서와의 거리를 지키도록 옮깁니다.
  private var columnIsPartial = false
  /// 마지막으로 옆으로 움직인 뒤의 커서 자리입니다. 줄을 다시 나눌 때 이 글자의 새 자리에 점을 맞춥니다.
  private var origin = 0
  private var movedAside = false
  /// 한 번에 넘어간 커서가 점과 한 글자 안팎으로 어긋나 있으면 점이 움직일 때까지 그대로 둡니다.
  private var hold: (cursor: Int, x: CGFloat)?
  /// 짧은 줄로 내려와 점이 줄 끝보다 오른쪽에 있을 때 그 줄에서 움직인 거리입니다.
  private var pulled = CGPoint.zero
  /// 나뉜 줄의 끝에서 옆으로 더 민 거리입니다.
  private var pushed: CGFloat = 0
  /// 앞뒤 글을 모를 때 옆으로 움직인 거리입니다.
  var blindDistance: CGFloat = 0
  private var sent: (move: Move, before: String, after: String)?
  /// 커서가 이모지 가운데에 놓였을 때 마저 옮길 거리와, 그때까지 합친 이동입니다.
  private var rest: (offset: Int, move: Move)?

  init(
    at finger: CGPoint, before: String, after: String, previous: CursorDrag? = nil, lineWidth: CGFloat,
    fontSize: CGFloat
  ) {
    font = .systemFont(ofSize: fontSize)
    self.lineWidth = max(100, lineWidth)
    lineHeight = fontSize * 1.3
    letter = Self.width("가", font)
    self.finger = finger
    unit = previous?.unit
    restart(Array(before), Array(after))
    if let previous { recall(previous) }
  }

  /// 같은 입력창에서 앞서 지나온 글이 있으면 지금 받은 글의 앞뒤에 붙여, 이미 아는 줄은 다시 알아보지 않습니다.
  private mutating func recall(_ previous: CursorDrag) {
    let (head, known) = (text.prefix(12), previous.text)
    guard head.count == 12 else { return }
    let places = known.indices.dropLast(11).filter { known[$0] == head[0] && known[$0..<($0 + 12)] == head }
    guard places.count == 1, let place = places.first else { return }
    if known.count - place >= text.count, Self.matches(known[place...], text[...]) {
      text += known[(place + text.count)...]
      endsText = previous.endsText
      endsLine = previous.endsLine
    }
    text = known[..<place] + text
    cursor += place
    origin = cursor
    startsText = previous.startsText
    // 그사이 글을 지워 기준 글자가 없어졌으면 글의 처음부터 다시 나눕니다.
    anchor = previous.anchor.map { $0 <= text.count ? $0 : 0 }
    layOut()
    point = position(of: cursor)
    columnIsPartial = anchor != nil && row <= firstParagraphEnd
  }

  /// 줄이 더 있는지 알아보려고 보낸 이동을 기다립니다. 글의 처음이나 끝이면 커서가 움직이지 않습니다.
  var looksForLine: Bool {
    if case .beyond = sent?.move { return true }
    return false
  }

  /// 커서에서 아는 글의 처음과 끝까지의 거리입니다. 앱이 지금 보여 주는 글보다 멀 수 있습니다.
  var known: ClosedRange<Int> { -Self.units(text[..<cursor])...Self.units(text[cursor...]) }

  /// 아는 글에서 앞뒤 글이 이렇게 보이는 모든 자리까지의 거리입니다. 앱이 세는 단위를 모르므로 두 가지로 셉니다.
  func distances(before: String, after: String) -> Set<Int> {
    let (head, tail) = (Array(before), Array(after))
    var distances: Set<Int> = []
    for index in 0...text.count where agrees(head, tail, at: index) {
      let path = text[min(index, cursor)..<max(index, cursor)]
      let sign = index < cursor ? -1 : 1
      distances.formUnion([sign * path.count, sign * Self.units(path)])
    }
    return distances
  }

  private static func units(_ text: ArraySlice<Character>) -> Int { text.reduce(0) { $0 + $1.utf16.count } }

  // MARK: 손가락

  mutating func move(to finger: CGPoint, at time: TimeInterval) {
    let (dx, dy) = (finger.x - self.finger.x, finger.y - self.finger.y)
    let distance = hypot(dx, dy)
    // 터치가 늦게 와도 실제 걸린 시간으로 속도를 잽니다. 가만히 있던 손가락이 움직이면 한 프레임 사이에 움직인 것으로 봅니다.
    let elapsed = self.time.map { time - $0 } ?? .infinity
    let gain = Self.gain(speed: distance / (elapsed < 0.05 ? max(elapsed, 1.0 / 120) : 1.0 / 60))
    self.finger = finger
    self.time = time
    guard !text.isEmpty else {
      blindDistance += dx * gain
      return
    }
    let row = self.row
    moveVertically(dy * gain)
    moveHorizontally(dx * gain)
    // 줄의 시작을 모르는 문단에서 옆으로 움직이면 지금 보이는 자리가 기준이 됩니다.
    if abs(dx) > abs(dy) {
      movedAside = true
      if anchor != nil, self.row <= firstParagraphEnd { columnIsPartial = true }
    }
    if self.row != row { pushed = 0 } else if abs(dx) > 2 * abs(dy) { flow(dx * gain) }
    // 앞에 글이 더 있을 수 있으면 알게 될 때까지 왼쪽으로 민 거리를 남깁니다.
    let isOpen = self.row == 0 && !startsText && text.first?.isNewline != true
    point.x = min(max(point.x, isOpen ? -(anchor == nil ? 3 * lineHeight : lineWidth) : 0), max(rows[self.row].width, lineWidth))
  }

  /// 기본 자판처럼 점은 글의 첫 줄과 마지막 줄을 벗어나지 않습니다. 그 너머를 아직 모르면 두 줄까지만 벗어나, 방향을 바꿨을 때
  /// 밀린 거리가 남지 않습니다.
  private mutating func moveVertically(_ distance: CGFloat) {
    let row = self.row
    point.y = min(max(point.y + distance, -2 * lineHeight), CGFloat(rows.count + 2) * lineHeight)
    stayInText()
    pulled = self.row == row ? CGPoint(x: pulled.x, y: pulled.y + distance) : .zero
  }

  private mutating func moveHorizontally(_ distance: CGFloat) {
    let width = rows[row].width
    if distance < 0, width > 0, point.x > width, !rows[row].wraps {
      // 위아래로 지나는 중이면 가로 위치를 기억하고, 옆으로 당기면 줄 끝에서 바로 움직입니다.
      pulled.x += distance
      if pulled.x < -lineHeight / 3, -pulled.x > 2 * abs(pulled.y) {
        point.x = min(point.x, width + pulled.x - distance)
      }
    } else {
      pulled = .zero
    }
    point.x += distance
  }

  /// 윗줄을 알게 되면 줄의 왼쪽으로 나가 있던 점을 윗줄의 오른쪽으로 옮깁니다.
  private mutating func enterRow() {
    while point.x < 0, row > 0, rows[row - 1].wraps {
      point.x += rows[row - 1].width
      point.y -= lineHeight
    }
  }

  /// 어림한 줄 끝은 실제 줄의 가운데일 수도 있습니다. 옆으로만 `edge`보다 더 밀면 이어지는 줄의 가운데 높이로 갑니다. 위아래로도
  /// 움직이는 중이면 넘어가지 않아 두 줄을 한꺼번에 지나지 않습니다. 줄바꿈은 넘지 않습니다.
  private mutating func flow(_ distance: CGFloat) {
    guard point.y >= 0, point.y < CGFloat(rows.count) * lineHeight else { return }
    let (row, forward) = (self.row, distance > 0)
    let isAtEnd = forward ? rows[row].wraps && point.x > rows[row].width : point.x < 0 && row > 0 && rows[row - 1].wraps
    guard isAtEnd else { return pushed = 0 }
    pushed = pushed * distance < 0 ? distance : pushed + distance
    // 앞에 글이 더 이어지는 `anchor`는 실제 줄의 시작이 아니므로 멈추지 않습니다.
    guard abs(pushed) > edge || rows[forward ? row + 1 : row].start == anchor else { return }
    pushed = 0
    let next = forward ? row + 1 : row - 1
    point = CGPoint(x: forward ? 0 : rows[next].width, y: (CGFloat(next) + 0.5) * lineHeight)
  }

  /// 처음부터 알지 못할 수도 있는 첫 문단의 마지막 줄입니다.
  private var firstParagraphEnd: Int { rows.firstIndex { !$0.wraps } ?? 0 }

  private var row: Int { min(max(0, Int((point.y / lineHeight).rounded(.down))), rows.count - 1) }

  /// 아는 글이 문장까지만 와서, 같은 줄에 글이 더 이어집니다.
  private var goesOn: Bool { !endsText && !endsLine && text.last?.isWhitespace == true }

  // MARK: 이동

  /// 다음에 커서를 옮길 거리를 앱이 세는 단위로 돌려줍니다. 앞서 옮긴 커서가 반영된 뒤에 부릅니다.
  mutating func step(before: String, after: String) -> Int {
    read(before: before, after: after)
    if movedAside {
      origin = cursor
      movedAside = false
    }
    let offset = text.isEmpty ? blindOffset() : nextOffset()
    sent?.before = before
    sent?.after = after
    return offset
  }

  private mutating func nextOffset() -> Int {
    if let rest {
      self.rest = nil
      sent = (rest.move, "", "")
      return rest.offset
    }
    // 앱은 커서 둘레의 글만 알려 줍니다. 점이 그 너머에 있으면 거리를 글자 수로 바꿔 한 번에 갑니다.
    let line = Int((point.y / lineHeight).rounded(.down))
    // 글자 수는 어림한 값이라 줄의 양 끝을 겨누면 옆줄에 떨어질 수 있습니다. 한 글자쯤 안쪽을 겨눕니다.
    let inside = min(max(point.x, letter), lineWidth - 1.5 * letter)
    let first = rows[0].x[0]
    let isLeft = line == 0 && point.x < first - letter / 2 && (anchor != nil || cursor == 0)
    if !startsText, line < 0 || isLeft {
      let distance = first - (line < 0 ? inside : point.x) - CGFloat(line) * lineWidth
      // 줄의 시작을 알면 그 앞은 줄바꿈입니다. 윗줄의 길이를 모르므로 한 칸만 넘어갑니다.
      return offset(beyond: anchor == nil || text.first?.isNewline == true ? 0 : distance, forward: false)
    }
    let last = rows.count - 1
    let distance = (line > last ? inside : point.x) - rows[last].width + CGFloat(line - last) * lineWidth
    if goesOn, line > last || (line == last && distance > letter / 2) {
      return offset(beyond: distance, forward: true)
    }
    if !endsText, line > last { return offset(beyond: 0, forward: true) }
    if let hold, hold.cursor == cursor, isNear(cursor), abs(point.x - hold.x) < letter / 2 { return 0 }
    hold = nil
    return offset(to: rows[row].nearest(point.x))
  }

  /// 점과 같은 줄에서 한 글자 안팎으로 떨어져 있습니다.
  private func isNear(_ index: Int) -> Bool {
    let position = position(of: index)
    // 줄의 시작을 모르면 다시 맞춰도 더 정확하지 않으므로 조금 더 봐줍니다.
    let slack = letter * (columnIsPartial ? 2.5 : 1.3)
    return Int(position.y / lineHeight) == row && abs(position.x - point.x) <= slack
  }

  /// 아는 글의 처음이나 끝에서 `distance`만큼 더 간 자리로 옮깁니다.
  private mutating func offset(beyond distance: CGFloat, forward: Bool) -> Int {
    let end = forward ? text.count : 0
    let offset = self.offset(to: end)
    guard cursor == end || sent?.move == .to(end) else { return offset }
    let shown = text.filter { !$0.isNewline }
    let count = unit == .utf16 ? shown.reduce(0) { $0 + $1.utf16.count } : shown.count
    let average = count == 0 ? letter : shown.reduce(0) { $0 + width($1) } / CGFloat(count)
    let isShort = forward ? isNearEnd : isNearStart
    let units = isShort ? 1 : max(1, Int((distance / average).rounded()))
    sent = (.beyond(forward: forward, units: units), "", "")
    return offset + (forward ? units : -units)
  }

  /// 앞뒤 글을 전혀 알려 주지 않는 앱에서는 한글 한 글자만큼 움직일 때마다 한 칸씩 옮깁니다.
  /// 정확히 절반이면 옮기지 않습니다. 옮기면 반대쪽으로 다시 절반이 남아 앞뒤로 끝없이 오갑니다.
  private mutating func blindOffset() -> Int {
    guard abs(blindDistance) > letter / 2 else { return 0 }
    let forward = blindDistance > 0
    blindDistance -= forward ? letter : -letter
    return forward ? 1 : -1
  }

  private mutating func offset(to target: Int) -> Int {
    guard target != cursor else { return 0 }
    let forward = target > cursor
    let path = forward ? text[cursor..<target] : text[target..<cursor]
    let units = path.reduce(0) { $0 + $1.utf16.count }
    if units > path.count, unit == nil { return probe(toward: target) }
    sent = (.to(target), "", "")
    let distance = unit == .character ? path.count : units
    return forward ? distance : -distance
  }

  /// 단위를 모르면 적게 가는 쪽인 보이는 글자로 세서 옮깁니다. 어느 앱에서도 목표를 지나치지 않습니다.
  private mutating func probe(toward target: Int) -> Int {
    let forward = target > cursor
    var (index, left) = (cursor, abs(target - cursor))
    while left > 0, let count = nextCount(from: index, forward: forward), count <= left {
      index += forward ? 1 : -1
      left -= count
    }
    if left == 0, looksSame(target, index) {
      // 같은 글이 이어져 어디에 닿았는지 가릴 수 없으면 가까운 이모지까지 나눠 갑니다.
      var end = cursor
      while let count = nextCount(from: end, forward: forward), count == 1 { end += forward ? 1 : -1 }
      if end != cursor {
        sent = (.to(end), "", "")
        return end - cursor
      }
      (index, left) = (cursor, 1)
      sent = (.probe(character: cursor + (forward ? 1 : -1), utf16: index, inside: left), "", "")
      return forward ? 1 : -1
    }
    sent = (.probe(character: target, utf16: index, inside: left), "", "")
    return target - cursor
  }

  /// `index`에서 옆 글자를 지날 때의 UTF-16 길이입니다.
  private func nextCount(from index: Int, forward: Bool) -> Int? {
    let next = forward ? index : index - 1
    return text.indices.contains(next) ? text[next].utf16.count : nil
  }

  private func looksSame(_ first: Int, _ second: Int) -> Bool {
    zip(text[..<first].suffix(8).reversed(), text[..<second].suffix(8).reversed()).allSatisfy(==)
      && zip(text[first...].prefix(8), text[second...].prefix(8)).allSatisfy(==)
  }

  // MARK: 앞뒤 글

  /// 앱이 알려 준 앞뒤 글로 커서 자리를 확인하고, 새로 알게 된 글을 더합니다.
  private mutating func read(before: String, after: String) {
    let (head, tail) = (Array(before), Array(after))
    let ignored = sent.map { $0.before == before && $0.after == after } ?? false
    let move = sent?.move
    sent = nil
    switch move {
    case .beyond(let forward, let units):
      if ignored { readEnd(forward: forward, units: units) } else { readBeyond(head, tail, forward: forward, units: units) }
    case .probe(let character, let utf16, let inside):
      unit = .utf16
      // 앱이 커서를 제자리로 되돌렸으면 처음부터 다시 옮깁니다.
      if ignored { return }
      let forward = character > cursor
      if agrees(head, tail, at: character) {
        unit = .character
        merge(head, tail, at: character)
      } else if inside > 0, let count = nextCount(from: utf16, forward: forward) {
        rest = (forward ? count - inside : inside - count, .to(utf16 + (forward ? 1 : -1)))
      } else if agrees(head, tail, at: utf16) {
        merge(head, tail, at: utf16)
      } else {
        restart(head, tail)
      }
    case .to(let index) where agrees(head, tail, at: index): merge(head, tail, at: index)
    case nil where !text.isEmpty && agrees(head, tail, at: cursor): merge(head, tail, at: cursor)
    default:
      if !text.isEmpty || !head.isEmpty || !tail.isEmpty { restart(head, tail) }
    }
  }

  /// 글 밖으로 나가는 이동은 앱이 무시합니다. 커서는 그대로 있으므로 한 칸으로 줄여 다시 알아봅니다.
  private mutating func readEnd(forward: Bool, units: Int) {
    if units > 1 {
      if forward { isNearEnd = true } else { isNearStart = true }
    } else if forward {
      endsText = true
      stayInText()
    } else {
      startsText = true
      edit { _ in }
      stayInText()
    }
  }

  /// 넘어가서 받은 글과 이미 아는 글 사이를 채웁니다.
  private mutating func readBeyond(_ head: [Character], _ tail: [Character], forward: Bool, units: Int) {
    let near = forward ? head.reversed() : tail
    let known = forward ? text.reversed() : text
    // 웹 화면은 글의 처음이나 끝에서 멈춥니다.
    if forward ? tail.isEmpty : head.isEmpty,
      let count = (0..<min(units, near.count + 1)).first(where: {
        near.count - $0 >= min(4, known.count) && Self.matches(near[$0...], known[...])
      }) {
      if forward { endsText = true } else { startsText = true }
      return fill(Array(near.prefix(count)), head, tail, forward: forward)
    }
    if unit != .utf16, near.count >= units, near.prefix(units).contains(where: { $0.utf16.count > 1 }),
      Self.matches(near[units...], known[...]), near.count > units || unit == .character {
      unit = .character
      return fill(Array(near.prefix(units)), head, tail, forward: forward)
    }
    var (count, left) = (0, units)
    while count < near.count, left > 0 {
      left -= unit == .character ? 1 : near[count].utf16.count
      count += 1
    }
    if left < 0 || near.first == "\u{FFFD}" || (forward ? tail.first : head.last) == "\u{FFFD}" {
      // 이모지 가운데에 섰으면 한 칸 더 갑니다.
      rest = (forward ? 1 : -1, .beyond(forward: forward, units: units + 1))
      return
    }
    guard Self.matches(near[count...], known[...]) else { return restart(head, tail) }
    var gap = Array(near.prefix(count))
    if left > 0 {
      // 받은 글이 줄 끝에서 끊겼으면 다음 글자는 줄바꿈입니다.
      if !forward, near.last?.isWhitespace != true {
        gap.append("\n")
        left -= 1
      }
      gap += Array(repeating: Self.unknown, count: left)
    }
    fill(gap, head, tail, forward: forward)
  }

  /// `gap`은 아는 글에서 먼 쪽부터 센 글자입니다.
  private mutating func fill(_ gap: [Character], _ head: [Character], _ tail: [Character], forward: Bool) {
    if forward {
      let next = text.count + gap.count
      edit { $0 += gap.reversed() + tail }
      cursor = next
      endsLine = tail.isEmpty
      isNearEnd = isNearEnd && gap.count == 1
    } else {
      edit(adding: head.count + gap.count) { $0 = head + gap + $0 }
      cursor = head.count
      isNearStart = isNearStart && gap.count == 1
    }
    stayInText()
    hold = gap.count > 1 && isNear(cursor) ? (cursor, point.x) : nil
  }

  private mutating func stayInText() {
    if startsText {
      point.y = max(point.y, 0)
      if row == 0 { point.x = max(point.x, 0) }
    }
    if endsText { point.y = min(point.y, CGFloat(rows.count) * lineHeight - 0.01) }
  }

  /// 커서가 `index`에 있을 때의 앞뒤 글이 맞는지 봅니다.
  private func agrees(_ head: [Character], _ tail: [Character], at index: Int) -> Bool {
    guard index >= 0, index <= text.count else { return false }
    let (known, rest) = (text[..<index], text[index...])
    let isEnd = { (character: Character?) in character.map { $0.isNewline || $0 == Self.unknown } ?? true }
    if head.isEmpty, !isEnd(known.last) { return false }
    if tail.isEmpty, !isEnd(rest.first), known.last?.isWhitespace != true { return false }
    return Self.matches(head.reversed(), known.reversed()) && Self.matches(tail[...], rest)
  }

  private static let unknown: Character = "\u{E000}"

  private static func matches(_ first: some Sequence<Character>, _ second: some Sequence<Character>) -> Bool {
    zip(first, second).allSatisfy { $0 == $1 || $0 == unknown || $1 == unknown }
  }

  private mutating func merge(_ head: [Character], _ tail: [Character], at index: Int) {
    let earlier = Array(head.dropLast(index))
    let later = Array(tail.dropFirst(text.count - index))
    let shown = max(0, index - head.count)..<min(text.count, index + tail.count)
    let fills = text[shown].contains(Self.unknown)
    cursor = index
    if !earlier.isEmpty || !later.isEmpty || fills {
      edit(adding: earlier.count) { text in
        if fills { text.replaceSubrange(shown, with: head.suffix(index) + tail.prefix(text.count - index)) }
        text = earlier + text + later
      }
      cursor += earlier.count
      hold = isNear(cursor) ? (cursor, point.x) : nil
      if !later.isEmpty { endsLine = false }
    }
    if cursor == text.count, tail.isEmpty { endsLine = true }
  }

  /// 글이 바뀌었거나 자리를 알 수 없으면 지금 커서에서 다시 시작합니다.
  private mutating func restart(_ head: [Character], _ tail: [Character]) {
    text = head + tail
    cursor = head.count
    origin = cursor
    startsText = false
    endsText = false
    isNearStart = false
    isNearEnd = false
    endsLine = tail.isEmpty
    rest = nil
    hold = nil
    pulled = .zero
    pushed = 0
    // 문단 중간부터 받았어도 받은 글의 처음이 줄의 시작인 것처럼 나눕니다. 짧은 글에서는 정말 시작일 때가 많습니다.
    anchor = Self.startsParagraph(head) ? nil : 0
    layOut()
    point = position(of: cursor)
    columnIsPartial = anchor != nil && row <= firstParagraphEnd
  }

  /// 앱은 커서 앞의 글을 지금 문장과 그 앞 문장까지 알려 주거나 문단을 모두 알려 줍니다. 문장이 둘이면 그 앞에 글이 더 있을 수
  /// 있습니다.
  private static func startsParagraph(_ head: [Character]) -> Bool {
    if head.first?.isNewline == true { return true }
    let line = head.prefix { !$0.isNewline }
    let ends = line.indices.dropLast(2).filter { ".!?".contains(line[$0]) && line[$0 + 1].isWhitespace }
    return line.count < head.count ? ends.count > 1 : ends.count != 1
  }

  /// 글을 더하거나 채우고 줄을 다시 나눕니다. 손가락이 움직인 것이 아니므로 점과 `origin`의 거리는 그대로입니다.
  private mutating func edit(adding count: Int = 0, _ change: (inout [Character]) -> Void) {
    let old = position(of: origin)
    let isFirst = old.y < CGFloat(firstParagraphEnd + 1) * lineHeight
    let wasNewline = text.first?.isNewline == true
    change(&text)
    if startsText {
      anchor = nil
    } else if count > 0 {
      let line = text.prefix { !$0.isNewline }
      if let anchor, line.count >= anchor + count {
        self.anchor = anchor + count
      } else if anchor == nil, !wasNewline, line.count >= count {
        // 문단의 처음이 아니었습니다. 나눈 줄은 그대로 두고 앞으로 이어 나눕니다.
        anchor = count
        columnIsPartial = isFirst
      } else {
        let head = text[count - 1].isNewline ? text[..<(count - 1)] : text[..<count]
        anchor = Self.startsParagraph(Array(head)) ? nil : 0
      }
    }
    let wasPartial = columnIsPartial
    layOut()
    origin += count
    let new = position(of: origin)
    point.y += new.y - old.y
    // 줄의 시작을 알게 되면 가로 위치도 실제 값으로 바꿉니다. 짧은 줄을 지나며 기억하던 가로 위치는 그대로입니다.
    let isKnown = anchor == nil || Int(new.y / lineHeight) > firstParagraphEnd
    if wasPartial, isKnown {
      columnIsPartial = false
      point.x += new.x - old.x
      if point.x < 0, point.y > 0 || !startsText {
        point.x += lineWidth
        point.y -= lineHeight
      } else if point.x > lineWidth {
        point.x -= lineWidth
        point.y += lineHeight
      }
    } else if columnIsPartial {
      enterRow()
    }
  }

  // MARK: 글자 자리

  private func position(of index: Int) -> CGPoint {
    let row = rows.lastIndex { $0.start <= index } ?? 0
    return CGPoint(
      x: rows[row].x[min(index - rows[row].start, rows[row].x.count - 1)],
      y: (CGFloat(row) + 0.5) * lineHeight)
  }

  private func width(_ character: Character) -> CGFloat {
    character == Self.unknown ? letter * 0.85 : Self.width(character, font)
  }

  /// iOS처럼 한글은 글자 사이에서, 다른 글은 단어 사이에서 줄을 나눕니다.
  private func canBreak(before index: Int) -> Bool {
    let previous = text[index - 1]
    let isHangul = previous.unicodeScalars.first.map { (0xAC00...0xD7A3).contains($0.value) } ?? false
    return previous.isWhitespace || previous == Self.unknown || (isHangul && !text[index].isPunctuation)
  }

  private mutating func layOut() {
    var above: [Row] = []
    var end = anchor ?? 0
    while end > 0 {
      above.append(rowBackward(to: end))
      end = above[above.count - 1].start
    }
    rows = above.reversed() + rowsForward(from: anchor ?? 0)
  }

  /// `end`에서 끝나는 한 줄입니다. 줄 끝의 빈칸은 폭을 넘쳐도 다음 줄로 넘어가지 않습니다.
  private func rowBackward(to end: Int) -> Row {
    var start = end
    while start > 0, text[start - 1].isWhitespace { start -= 1 }
    var used: CGFloat = 0
    // 한 줄보다 넓은 글자도 한 글자는 담습니다.
    while start > 0, start == end || used + width(text[start - 1]) <= lineWidth {
      start -= 1
      used += width(text[start])
    }
    if start > 0, let next = (start..<end).first(where: { canBreak(before: $0) }) { start = next }
    // 앞의 글을 아직 모르면 줄 끝을 오른쪽에 맞춥니다.
    var row = Row(start: start, x: [start > 0 ? 0 : max(0, lineWidth - used)], wraps: true)
    for character in text[start..<end] { row.x.append(row.width + width(character)) }
    return row
  }

  /// 줄바꿈으로 나누고, 넘치는 줄은 더 나눕니다.
  private func rowsForward(from start: Int) -> [Row] {
    var rows: [Row] = []
    var row = Row(start: start)
    var wordStart = start
    for index in start..<text.count {
      let character = text[index]
      if character.isNewline {
        rows.append(row)
        row = Row(start: index + 1)
        wordStart = index + 1
        continue
      }
      let width = width(character)
      if !character.isWhitespace, row.width + width > lineWidth, index > row.start {
        // 한 단어가 한 줄보다 길면 글자 사이에서 나눕니다.
        let cut = wordStart > row.start ? wordStart : index
        let kept = cut - row.start
        rows.append(Row(start: row.start, x: Array(row.x[...kept]), wraps: true))
        row = Row(start: cut, x: row.x[kept...].map { $0 - row.x[kept] })
      }
      row.x.append(row.width + width)
      if index + 1 == text.count || canBreak(before: index + 1) { wordStart = index + 1 }
    }
    return rows + [row]
  }

  /// 속도(pt/초)별 이동 비율입니다. 천천히 움직이면 손가락과 거의 같고, 빠를수록 멀리 갑니다.
  ///
  /// iOS 27 기본 자판은 속도가 아니라 터치 한 번에 움직인 거리로 비율을 정합니다. 60Hz인 시뮬레이터에서 잰 거리별 비율을 터치가
  /// 120Hz로 오는 iPhone에 맞춰 속도로 바꿨습니다.
  private static let gains: [(speed: Double, gain: Double)] = [
    (100, 1.04), (200, 1.1), (400, 1.4), (600, 1.7), (1000, 2.1), (1600, 2.45), (2400, 2.8),
    (3600, 3.1), (5000, 3.5),
  ]

  static func gain(speed: Double) -> Double {
    guard let next = gains.firstIndex(where: { speed < $0.speed }) else { return gains.last?.gain ?? 1 }
    guard next > 0 else { return gains[0].gain }
    let (low, high) = (gains[next - 1], gains[next])
    return low.gain + (high.gain - low.gain) * (speed - low.speed) / (high.speed - low.speed)
  }

  private static var widths: (size: CGFloat, of: [Character: CGFloat]) = (0, [:])

  /// 같은 글꼴도 크기에 따라 자간이 달라 실제 크기로 잽니다.
  private static func width(_ character: Character, _ font: UIFont) -> CGFloat {
    if widths.size != font.pointSize { widths = (font.pointSize, [:]) }
    if let width = widths.of[character] { return width }
    let width = max(4, (String(character) as NSString).size(withAttributes: [.font: font]).width)
    widths.of[character] = width
    return width
  }
}
