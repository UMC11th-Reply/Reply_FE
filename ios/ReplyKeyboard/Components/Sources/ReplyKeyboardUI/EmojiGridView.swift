import UIKit

/// 가로로 넘기는 이모지 목록입니다. 보이는 칸만 만들어 재사용합니다.
final class EmojiGridView: UICollectionView {
  var onEmoji: (Character) -> Void = { _ in }
  /// 넘겨서 다른 카테고리가 보이면 알립니다.
  var onCategory: (EmojiCategory) -> Void = { _ in }

  /// 가로 방향에서는 iOS 기본 이모지 자판처럼 네 줄을 세 줄로 줄이고 이모지도 작게 그립니다.
  var compact = false {
    didSet {
      guard compact != oldValue else { return }
      laidOutSize = .zero
      setNeedsLayout()
    }
  }

  // iOS 기본 이모지 자판에서 잰 값입니다. 칸의 폭은 화면 폭과 관계없이 같아서, 넓은 기기에는 더 많은 열이 보입니다.
  // 줄 간격은 기본 자판이 54이고, 여기서는 목록 높이를 줄 수로 나눠 정합니다.
  private var columnWidth: CGFloat { compact ? 40 : 54.3 }
  private var rowHeight: CGFloat { bounds.height / (compact ? 3 : 4) }
  /// 첫 칸과 화면 끝 사이의 여백입니다.
  private var edge: CGFloat { compact ? 8 : 7.5 }
  private let sectionGap: CGFloat = 14
  /// 목록을 툴바 쪽 빈 곳까지 넓히는 길이입니다. 그만큼 줄 간격이 기본 자판에 가까워집니다.
  static func topOverlap(compact: Bool) -> CGFloat { compact ? 0 : 4 }
  fileprivate var pictureSide: CGFloat { compact ? 40 : EmojiRenderer.size.width }

  private let flow = UICollectionViewFlowLayout()
  private let sections: [[Character]]
  private let renderer = EmojiRenderer()
  private(set) var category = EmojiCategory.people
  /// 누르고 있는 칸을 누른 순서대로 담습니다. 두 손가락으로 같은 칸을 누르면 두 번 담습니다.
  private var pressed: [EmojiCell] = []
  /// 맨 앞에 보이는 이모지입니다.
  private var first = IndexPath(item: 0, section: 0)
  private var laidOutSize = CGSize.zero

  init(sections: [[Character]] = EmojiList.sections) {
    self.sections = sections
    super.init(frame: .zero, collectionViewLayout: flow)
    flow.scrollDirection = .horizontal
    flow.minimumLineSpacing = 0
    flow.minimumInteritemSpacing = 0
    backgroundColor = .clear
    // 기본 자판의 스크롤 막대는 목록 아래쪽, 카테고리 줄에 살짝 걸친 자리에 있습니다.
    showsHorizontalScrollIndicator = true
    horizontalScrollIndicatorInsets.bottom = -4.5
    clipsToBounds = false
    alwaysBounceHorizontal = true
    contentInsetAdjustmentBehavior = .never
    delaysContentTouches = false
    allowsSelection = false
    scrollsToTop = false
    if #available(iOS 26.0, *) {
      // 가장자리에 붙는 흐림 효과가 첫 줄 이모지와 배경을 흐리게 합니다.
      for edge in [topEdgeEffect, bottomEdgeEffect, leftEdgeEffect, rightEdgeEffect] {
        edge.isHidden = true
      }
    }
    dataSource = self
    delegate = self
    register(EmojiCell.self, forCellWithReuseIdentifier: EmojiCell.id)
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) { nil }

  override func layoutSubviews() {
    if laidOutSize != bounds.size, bounds.width > 0 {
      // 화면을 돌려도 맨 앞에 보던 이모지를 그대로 맨 앞에 둡니다.
      laidOutSize = bounds.size
      // 나눗셈 오차로 줄 높이의 합이 목록보다 커지면 한 줄이 빠집니다.
      flow.itemSize = CGSize(width: columnWidth, height: (rowHeight * 100).rounded(.down) / 100)
      flow.invalidateLayout()
      scroll(to: first)
      showPosition()
    }
    super.layoutSubviews()
  }

  func show(_ category: EmojiCategory) {
    guard category.rawValue < sections.count, !sections[category.rawValue].isEmpty else { return }
    cancelPressed()
    first = IndexPath(item: 0, section: category.rawValue)
    scroll(to: first)
    showPosition()
    select(category)
  }

  private func scroll(to index: IndexPath) {
    guard index.section < sections.count, index.item < sections[index.section].count else { return }
    layoutIfNeeded()
    guard let frame = flow.layoutAttributesForItem(at: index)?.frame else { return }
    let end = max(0, flow.collectionViewContentSize.width - bounds.width)
    setContentOffset(CGPoint(x: min(max(0, frame.minX - edge), end), y: 0), animated: false)
  }

  /// 목록의 어디쯤인지 스크롤 막대를 잠깐 보여 줍니다. 막대가 사라질 때까지 시스템이 목록을 붙잡으므로 이미 닫혔으면 하지 않습니다.
  private func showPosition() {
    DispatchQueue.main.async { [weak self] in
      if self?.window != nil { self?.flashScrollIndicators() }
    }
  }

  private func select(_ category: EmojiCategory) {
    guard self.category != category else { return }
    self.category = category
    onCategory(category)
  }

  func emoji(at point: CGPoint) -> Character? {
    indexPathForItem(at: point).map { sections[$0.section][$0.item] }
  }

  // MARK: 터치

  /// 누르고 있던 이모지를 모두 입력합니다. 다른 손가락이 자판의 키에 닿았을 때 누른 순서대로 들어가게 합니다.
  func sendPressed() {
    release(count: pressed.count)
  }

  /// 누르고 있던 이모지를 입력하지 않고 놓습니다.
  func cancelPressed() {
    for cell in pressed { cancel(cell) }
  }

  fileprivate func press(_ cell: EmojiCell) {
    pressed.append(cell)
    cell.isPressed = true
  }

  /// 먼저 누른 이모지가 아직 눌려 있으면 함께 입력해 순서를 지킵니다.
  fileprivate func release(_ cell: EmojiCell) {
    if let index = pressed.firstIndex(where: { $0 === cell }) { release(count: index + 1) }
  }

  private func release(count: Int) {
    let cells = pressed.prefix(count)
    pressed.removeFirst(count)
    for cell in cells {
      cell.isPressed = pressed.contains { $0 === cell }
      if let emoji = cell.emoji { onEmoji(emoji) }
    }
  }

  fileprivate func cancel(_ cell: EmojiCell) {
    pressed.removeAll { $0 === cell }
    cell.isPressed = false
  }
}

extension EmojiGridView: UICollectionViewDataSource, UICollectionViewDelegateFlowLayout {
  func numberOfSections(in collectionView: UICollectionView) -> Int { sections.count }

  func collectionView(_ collectionView: UICollectionView, numberOfItemsInSection section: Int)
    -> Int
  {
    sections[section].count
  }

  func collectionView(_ collectionView: UICollectionView, cellForItemAt index: IndexPath)
    -> UICollectionViewCell
  {
    let cell = dequeueReusableCell(withReuseIdentifier: EmojiCell.id, for: index)
    if let cell = cell as? EmojiCell {
      cell.grid = self
      let emoji = sections[index.section][index.item]
      cell.show(emoji, image: renderer.image(for: emoji, scale: traitCollection.displayScale))
    }
    return cell
  }

  func collectionView(
    _ collectionView: UICollectionView, layout: UICollectionViewLayout,
    insetForSectionAt section: Int
  ) -> UIEdgeInsets {
    let last = section == sections.count - 1
    return UIEdgeInsets(
      top: 0, left: section == 0 ? edge : 0, bottom: 0, right: last ? edge : sectionGap)
  }

  func scrollViewDidScroll(_ scrollView: UIScrollView) {
    guard isDragging || isDecelerating else { return }
    let start = CGPoint(x: bounds.minX + edge + columnWidth / 2, y: rowHeight / 2)
    if let index = indexPathForItem(at: start) { first = index }
    let center = CGPoint(x: bounds.midX, y: rowHeight / 2)
    if let section = indexPathForItem(at: center)?.section,
      let category = EmojiCategory(rawValue: section)
    {
      select(category)
    }
  }
}

final class EmojiCell: UICollectionViewCell {
  static let id = "emoji"

  weak var grid: EmojiGridView?
  private(set) var emoji: Character?
  var isPressed = false {
    didSet { highlight.isHidden = !isPressed }
  }
  private let highlight = UIView()
  private let picture = UIImageView()

  override init(frame: CGRect) {
    super.init(frame: frame)
    highlight.backgroundColor = UIColor(.pressedEmoji)
    highlight.isHidden = true
    contentView.addSubview(highlight)
    contentView.addSubview(picture)
    isMultipleTouchEnabled = true
    isAccessibilityElement = true
    accessibilityTraits = .keyboardKey
  }

  @available(*, unavailable)
  required init?(coder: NSCoder) { nil }

  override func layoutSubviews() {
    super.layoutSubviews()
    let side = grid?.pictureSide ?? bounds.width
    let center = CGPoint(x: contentView.bounds.midX, y: contentView.bounds.midY)
    picture.bounds.size = CGSize(width: side, height: side)
    picture.center = center
    highlight.bounds.size = CGSize(width: side * 0.85, height: side * 1.03)
    highlight.center = center
    highlight.layer.cornerRadius = side * 0.2
  }

  func show(_ emoji: Character, image: UIImage) {
    self.emoji = emoji
    picture.image = image
    accessibilityLabel = String(emoji)
  }

  override func prepareForReuse() {
    super.prepareForReuse()
    grid?.cancel(self)
    picture.image = nil
  }

  // 여러 손가락으로 빠르게 눌러도 빠지지 않도록 칸마다 직접 받습니다. 목록을 넘기면 시스템이 취소합니다.
  override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
    for _ in touches { grid?.press(self) }
  }

  override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
    for _ in touches { grid?.release(self) }
  }

  override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
    grid?.cancel(self)
  }

  override func accessibilityActivate() -> Bool {
    guard let grid, let emoji else { return false }
    grid.onEmoji(emoji)
    return true
  }
}
