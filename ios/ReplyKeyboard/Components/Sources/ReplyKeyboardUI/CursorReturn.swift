import UIKit

/// 문서를 고치는 입력입니다. 자판 전환과 Shift는 누를 때 바로 반영하므로, 글자는 그때의 자판으로 정해진 값을 담습니다.
public enum KeyboardEdit: Equatable {
    /// 앞 자모와 조합할 한글 자모입니다.
    case compose(Character)
    case insert(String)
    /// 값은 삭제를 누르고 있는 동안 반복한 횟수입니다.
    case delete(Int)
    /// 조합하던 음절을 끝냅니다.
    case endSyllable
}

/// 정중 변환이 글을 읽느라 옮긴 커서를 원래 자리로 되돌리고, 돌아올 때까지 들어온 입력을 모아 둡니다.
///
/// 읽던 이동이 끝난 것을 확인한 뒤 되돌리는 이동을 보내고, 원래 자리의 앞뒤 글이 다시 보일 때 모은 입력을 넣습니다.
/// 입력창이 바뀌거나 글자가 선택되거나 원래 자리를 확인할 수 없으면 모은 입력을 버립니다.
@MainActor
public final class CursorReturn {
    private struct Move {
        let document: UUID
        /// 글을 읽기 시작할 때의 앞뒤 글입니다.
        let start: (before: String, after: String)
        var cursor: DraftCursor
        var isReturning = false
    }

    private let proxy: () -> UITextDocumentProxy
    private let document: () -> UUID?
    private let apply: (KeyboardEdit) -> Void
    private var move: Move?
    private var edits: [KeyboardEdit] = []
    private var timer: Timer?

    public init(
        proxy: @escaping () -> UITextDocumentProxy, document: @escaping () -> UUID?,
        apply: @escaping (KeyboardEdit) -> Void
    ) {
        self.proxy = proxy
        self.document = document
        self.apply = apply
    }

    public var isActive: Bool { move != nil }

    /// `cursor`의 마지막 이동은 아직 반영되지 않았을 수 있습니다.
    public func begin(in document: UUID, from cursor: DraftCursor, to start: (before: String, after: String)) {
        finish(applying: false)
        move = Move(document: document, start: start, cursor: cursor)
        check()
        guard isActive else { return }
        // 앱이 변경을 알리지 않아도 확인합니다.
        timer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { [weak self] timer in
            guard let self else { return timer.invalidate() }
            MainActor.assumeIsolated { self.check() }
        }
    }

    /// 커서가 돌아오는 중이면 입력을 모아 두고 `true`를 돌려줍니다. `false`면 바로 입력해야 합니다.
    public func hold(_ edit: KeyboardEdit) -> Bool {
        guard let move else { return false }
        // 이미 다른 입력창이거나 글자를 선택했으면 앞서 모은 입력만 버립니다.
        guard isSafe(move) else {
            finish(applying: false)
            return false
        }
        edits.append(edit)
        return true
    }

    public func textDidChange() {
        guard isActive else { return }
        move?.cursor.markNotified()
        check()
    }

    /// 키보드를 닫을 때 부릅니다. 커서는 계속 되돌립니다.
    public func dropEdits() { edits = [] }

    private func isSafe(_ move: Move) -> Bool {
        let proxy = proxy()
        return document() == move.document && proxy.isSecureTextEntry != true && (proxy.selectedText ?? "").isEmpty
    }

    private func check() {
        guard var move else { return }
        guard isSafe(move) else { return finish(applying: false) }
        let proxy = proxy()
        let before = proxy.documentContextBeforeInput ?? ""
        let after = proxy.documentContextAfterInput ?? ""
        let cursor = move.cursor
        guard cursor.isReported else { return }
        var progress = cursor.progress(before: before, after: after, settled: cursor.isSettled)
        // 앱이 끝내 알리지 않아 옮겨졌는지 알 수 없습니다.
        let isUnsure = progress == .waiting && cursor.isOverdue
        if isUnsure { progress = cursor.progress(before: before, after: after, settled: true) }
        var isIgnored = progress == .ignored
        switch progress {
        case .waiting:
            // 앱이 알린 뒤에도 옮기기 전 그대로면 무시된 이동입니다. 되돌리는 이동이 무시되면 제자리가 아닙니다.
            isIgnored = !move.isReturning && cursor.isUnchanged(before: before, after: after)
            guard isIgnored, cursor.isSettled || isUnsure else {
                if isUnsure { finish(applying: false) }
                return
            }
        case .changed:
            // 먼저 알리는 앱에서는 iOS가 짐작한 글이 아직 보일 수 있어, 잠시 뒤에도 다르면 버립니다.
            if cursor.isSettled || cursor.isOverdue { finish(applying: false) }
            return
        case .arrived, .ignored: break
        }
        // 되돌리는 이동을 보내면 원래 자리의 글과 다시 대조하므로, 확실하지 않아도 입력을 아직 버리지 않습니다.
        guard !move.isReturning,
              let step = move.cursor.requestReturn(to: move.start, before: before, after: after, isIgnored: isIgnored)
        else { return finish(applying: !isUnsure) }
        move.isReturning = true
        self.move = move
        proxy.adjustTextPosition(byCharacterOffset: step)
    }

    /// 넣는 도중 다시 불려도 같은 입력을 두 번 넣지 않도록 상태를 먼저 비웁니다.
    private func finish(applying: Bool) {
        timer?.invalidate()
        timer = nil
        move = nil
        let waiting = edits
        edits = []
        if applying { waiting.forEach(apply) }
    }
}
