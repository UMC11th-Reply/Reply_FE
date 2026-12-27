/// 초안을 읽는 동안 시작점에서 이동한 거리와 마지막 요청의 반영 여부를 추적합니다.
public struct DraftCursor {
    public enum Progress: Equatable { case waiting, arrived, changed }

    private var before = ""
    private var after = ""
    private var endContext: String?
    private var step = 0
    public private(set) var confirmedOffset = 0

    public init() {}

    /// 직전 이동이 확인된 뒤에만 다음 이동을 요청합니다. 거리는 UTF-16 단위입니다.
    public mutating func request(_ offset: Int, before: String, after: String, endContext: String? = nil) {
        confirmedOffset += step
        step = offset
        self.before = before
        self.after = after
        self.endContext = endContext
    }

    public var requestedOffset: Int { confirmedOffset + step }

    public func progress(before left: String, after right: String) -> Progress {
        guard step != 0 else { return .arrived }
        if left.isEmpty && right.isEmpty || (left == before && right == after) { return .waiting }
        // 호스트가 이동 전후에 서로 다른 길이의 문맥을 줄 수 있습니다.
        if step < 0 {
            guard !right.isEmpty else { return .changed }
            return right.hasPrefix(before) || before.hasPrefix(right) ? .arrived : .changed
        }
        // 처음부터 끝으로 복귀할 때는 마지막으로 보이던 끝 문장과 대조합니다.
        if endContext != nil && !right.isEmpty { return .changed }
        let expected = endContext ?? after
        guard !left.isEmpty else { return .changed }
        return left.hasSuffix(expected) || expected.hasSuffix(left) ? .arrived : .changed
    }
}
