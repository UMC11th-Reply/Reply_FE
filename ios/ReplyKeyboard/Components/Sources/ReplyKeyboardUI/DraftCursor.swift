import Foundation

/// 초안을 읽는 동안 시작점에서 이동한 거리와 마지막 요청의 반영 여부를 추적합니다.
///
/// 앱은 커서 둘레의 글만 알려 줍니다. 줄 끝에서는 다음 줄이 있어도 뒤 글이 비고, 빈 줄에서는 앞 글이 줄바꿈 하나일 수 있습니다.
/// 글이 빈 줄로 시작하면 맨 앞에서는 앞뒤가 모두 빕니다. 글 밖으로 나가는 이동은 앱이 통째로 무시합니다.
public struct DraftCursor {
    public enum Progress: Equatable { case waiting, arrived, ignored, changed }

    private var before = ""
    private var after = ""
    private var destination: (before: String, after: String)?
    private var step = 0
    private var isProbe = false
    /// 글의 끝을 찾다가 빈 줄을 만나면, 앞뒤 글이 빈 줄과 다른 윗줄 끝(또는 글의 맨 앞)에서 그 빈 줄까지의 거리입니다.
    private var blankDepth = 0
    private var reachedEnd = false
    private var requestedAt = Date()
    private var notifiedAt: Date?
    public private(set) var confirmedOffset = 0

    public init() {}

    /// 직전 이동이 확인된 뒤에만 다음 이동을 요청합니다. 거리는 UTF-16 단위입니다.
    /// 여러 줄을 한 번에 건너 이미 본 자리로 돌아갈 때는 그 자리의 앞뒤 글을 `destination`으로 넘깁니다.
    public mutating func request(
        _ offset: Int, before: String, after: String, destination: (before: String, after: String)? = nil
    ) {
        confirmedOffset += step
        step = offset
        self.before = before
        self.after = after
        self.destination = destination
        isProbe = false
        requestedAt = Date()
        notifiedAt = nil
    }

    /// 읽기를 멈추고 시작점으로 돌아가는 이동을 요청하고 그 거리를 돌려줍니다. 이미 시작점이면 `nil`입니다.
    public mutating func requestReturn(
        to start: (before: String, after: String), before: String, after: String, isIgnored: Bool
    ) -> Int? {
        if isIgnored { step = 0 }
        let offset = -requestedOffset
        guard offset != 0 else { return nil }
        request(offset, before: before, after: after, destination: start)
        return offset
    }

    /// 앱이 변경을 알릴 때 부릅니다.
    public mutating func markNotified() { notifiedAt = Date() }

    /// 앱이 알린 뒤 앞뒤 글이 바뀔 시간이 지났습니다. Safari는 옮기기 전에도 한 번 알립니다.
    var isSettled: Bool { notifiedAt.map { -$0.timeIntervalSinceNow >= 0.05 } ?? false }
    /// 앱이 알렸는데도 이만큼 지나 그대로면 무시된 이동으로 봅니다.
    var isLikelyIgnored: Bool { notifiedAt.map { -$0.timeIntervalSinceNow >= 0.3 } ?? false }
    /// iOS는 앱이 알리기 전까지 옮긴 뒤의 글을 짐작해 보여 주며, 실제와 다를 수 있습니다. 알리지 않는 앱에서만 기다린 뒤 보이는 글을 믿습니다.
    var isReported: Bool { notifiedAt != nil || -requestedAt.timeIntervalSinceNow >= 1 }
    /// 이동이 반영되기를 기다리는 한도입니다.
    public static let timeLimit: TimeInterval = 2
    var isOverdue: Bool { -requestedAt.timeIntervalSinceNow >= Self.timeLimit }

    func isUnchanged(before left: String, after right: String) -> Bool { left == before && right == after }

    public var requestedOffset: Int { confirmedOffset + step }

    /// 글의 끝으로 가는 다음 이동을 요청하고 그 거리를 돌려줍니다. 끝에 있으면 `nil`입니다.
    ///
    /// 줄 끝에서는 한 칸 더 가 봐서 무시되면 끝으로 봅니다. 빈 줄에서는 옮겨져도 앞뒤 글이 같아 무시된 것과 구분되지 않으므로,
    /// 윗줄 끝으로 돌아가 그 빈 줄보다 한 칸 더 멀리 가 봅니다.
    public mutating func requestTowardEnd(before left: String, after right: String, isIgnored: Bool) -> Int? {
        if reachedEnd { return nil }
        if isIgnored {
            step = 0
            reachedEnd = true
            if blankDepth == 0 { return nil }
            request(blankDepth, before: left, after: right)
        } else if Self.isBlankLine(left, right) {
            // 윗줄 끝에서 온 것이면 거리를 이미 알므로 한 번에 돌아가고, 아니면 윗줄 끝이 나올 때까지 한 줄씩 올라갑니다.
            let knowsDepth = isProbe && blankDepth > 0
            blankDepth += 1
            request(knowsDepth ? -blankDepth : -1, before: left, after: right)
        } else if blankDepth > 0, step < 0 {
            request(blankDepth + 1, before: left, after: right)
            isProbe = true
        } else {
            blankDepth = 0
            request(right.isEmpty ? 1 : right.utf16.count, before: left, after: right)
            isProbe = right.isEmpty
        }
        return step
    }

    /// `settled`는 앱이 변경을 알린 뒤 잠시 지나도 앞뒤 글이 그대로일 때 켭니다.
    public func progress(before left: String, after right: String, settled: Bool = false) -> Progress {
        guard step != 0 else { return .arrived }
        // 이미 본 자리로 돌아갈 때는 그때 보이던 앞뒤 글과 대조합니다.
        if let destination {
            let isThere = Self.isSamePlace((left, right), destination)
            // 돌아갈 자리가 옮기기 전이나 옮기는 중과 똑같이 보일 수 있어 잠시 뒤 확정합니다.
            if Self.isSamePlace((left, right), (before, after)) || (left.isEmpty && right.isEmpty) {
                return settled && isThere ? .arrived : .waiting
            }
            return isThere ? .arrived : .changed
        }
        // 지나온 글입니다. 앱이 알려 준 글보다 멀리 갔으면 빈 줄을 지나온 것이라 줄바꿈으로 시작합니다.
        let crossed = step < 0 ? String(before.utf16.suffix(-step)) ?? before : after
        let startsWithNewline = crossed.first?.isNewline == true
        if isUnchanged(before: left, after: right) {
            guard settled else { return .waiting }
            if isProbe { return .ignored }
            // 빈 줄이 이어지면 한 줄 위로 옮겨도 앞뒤 글이 같습니다.
            return step == -1 && Self.isBlankLine(before, after) ? .arrived : .waiting
        }
        if left.isEmpty && right.isEmpty {
            return settled && step < 0 && startsWithNewline ? .arrived : .waiting
        }
        // 호스트가 이동 전후에 서로 다른 길이의 문맥을 줄 수 있습니다.
        if step < 0 {
            // 지나온 글이 줄바꿈으로 시작하면 커서는 앞줄의 끝에 있어 뒤 글이 비어 있습니다.
            guard !right.isEmpty else { return startsWithNewline ? .arrived : .changed }
            return right.hasPrefix(crossed) || crossed.hasPrefix(right) ? .arrived : .changed
        }
        guard !left.isEmpty else { return .changed }
        if isProbe {
            // 줄바꿈을 지나면 새 줄의 글만 보이거나 앞줄에 줄바꿈이 붙어 보입니다.
            let (line, known) = (Self.trimmingNewlines(left.dropLast()), Self.trimmingNewlines(before[...]))
            return known.hasSuffix(line) || line.hasSuffix(known) ? .arrived : .changed
        }
        return left.hasSuffix(after) || after.hasSuffix(left) ? .arrived : .changed
    }

    /// 같은 자리라도 앱이 알려 주는 글의 길이는 다를 수 있습니다. 비어 있는지는 같아야 합니다.
    private static func isSamePlace(
        _ shown: (before: String, after: String), _ known: (before: String, after: String)
    ) -> Bool {
        shown.before.isEmpty == known.before.isEmpty && shown.after.isEmpty == known.after.isEmpty
            && (shown.before.hasSuffix(known.before) || known.before.hasSuffix(shown.before))
            && (shown.after.hasPrefix(known.after) || known.after.hasPrefix(shown.after))
    }

    private static func isBlankLine(_ before: String, _ after: String) -> Bool {
        before.count == 1 && before.first?.isNewline == true && after.isEmpty
    }

    private static func trimmingNewlines(_ text: Substring) -> Substring {
        var text = text
        while text.last?.isNewline == true { text.removeLast() }
        return text
    }
}
