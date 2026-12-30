import UIKit
import XCTest

@testable import ReplyKeyboardUI

/// 정중 변환이 글을 읽다 멈춘 뒤, 커서가 돌아오고 그동안의 입력이 제자리에 들어가는지 확인합니다.
@MainActor
final class CursorReturnTests: XCTestCase {
    /// 이동은 `delay` 뒤에 반영됩니다. 이동과 편집은 보낸 순서대로 처리하고, 글 밖으로 나가는 이동은 무시합니다.
    private final class Field: NSObject, UITextDocumentProxy {
        /// 이동이 반영되기 전에 보이는 글입니다. `guess`는 iOS 27.0에서 잰 동작으로, 알고 있던 앞뒤 글 안에서만 옮겨 보여 줍니다.
        enum Pending { case old, blank, guess }

        var identifier = UUID()
        var text: [Character]
        var place: Int
        var delay = 0.01
        var pending = Pending.old
        /// Safari처럼 옮기기 전에도 한 번 알립니다.
        var notifiesTwice = false
        var notifies = true
        var isSecureTextEntry = false
        var selectedText: String?
        var onChange: () -> Void = {}
        private(set) var moves = 0
        private var work: [() -> Void] = []

        init(_ text: String, _ place: Int) {
            self.text = Array(text)
            self.place = place
        }

        var string: String { String(text) }
        var hasText: Bool { !text.isEmpty }
        var documentIdentifier: UUID { identifier }
        var documentInputMode: UITextInputMode? { nil }

        /// 앱은 커서가 있는 줄만 알려 줍니다. iOS는 줄 가운데에서 앞줄까지 알려 줄 때도 있습니다.
        private var context: (String, String) {
            let (head, tail) = (text[..<place], text[place...])
            let after = String(tail.prefix { $0 != "\n" })
            let isLong = pending == .guess && !after.isEmpty
            guard !isLong, let newline = head.lastIndex(of: "\n") else { return (String(head), after) }
            let line = String(head[(newline + 1)...])
            return (line.isEmpty ? "\n" : line, after)
        }
        private var shown: (String, String) {
            guard moves > 0 else { return context }
            switch pending {
            case .old: return context
            case .blank: return ("", "")
            case .guess: return guess
            }
        }
        private var guess = ("", "")
        var documentContextBeforeInput: String? { shown.0 }
        var documentContextAfterInput: String? { shown.1 }

        /// 거리는 UTF-16 단위입니다.
        private func destination(from place: Int, by offset: Int) -> Int? {
            let units = String(text[..<place]).utf16.count + offset
            return (0...text.count).first { String(text[..<$0]).utf16.count == units }
        }
        func adjustTextPosition(byCharacterOffset offset: Int) {
            let known = shown
            let line = Array((known.0 + known.1).utf16)
            let split = min(max(0, known.0.utf16.count + offset), line.count)
            guess = (String(decoding: line[..<split], as: UTF16.self), String(decoding: line[split...], as: UTF16.self))
            moves += 1
            work.append { [self] in place = destination(from: place, by: offset) ?? place }
            if notifiesTwice { DispatchQueue.main.asyncAfter(deadline: .now() + delay / 2) { self.onChange() } }
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [self] in
                moves -= 1
                work.removeFirst()()
                guess = context
                if moves == 0 { flush() }
                if notifies { onChange() }
            }
        }
        private func flush() {
            let rest = work
            work = []
            rest.forEach { $0() }
        }
        private func edit(_ change: @escaping () -> Void) { moves > 0 ? work.append(change) : change() }
        func insertText(_ value: String) {
            edit { [self] in
                text.insert(contentsOf: Array(value), at: place)
                place += value.count
            }
        }
        func deleteBackward() {
            edit { [self] in
                guard place > 0 else { return }
                place -= 1
                text.remove(at: place)
            }
        }
        func setMarkedText(_ markedText: String, selectedRange: NSRange) {}
        func unmarkText() {}
    }

    /// 컨트롤러처럼 글의 끝을 찾다가 멈춥니다.
    @MainActor
    private final class Reader {
        let field: Field
        private(set) var applied: [KeyboardEdit] = []
        private(set) var appliedWhileMoving = false
        private(set) var cursor = DraftCursor()
        private let start: (before: String, after: String)
        private var isReading = true
        private(set) lazy var cursorReturn = CursorReturn(
            proxy: { [unowned self] in field }, document: { [unowned self] in field.identifier },
            apply: { [unowned self] in apply($0) })

        init(_ field: Field) {
            self.field = field
            start = (field.documentContextBeforeInput ?? "", field.documentContextAfterInput ?? "")
            field.onChange = { [weak self] in self?.changed() }
            step(isIgnored: false)
        }
        private func changed() {
            cursorReturn.textDidChange()
            guard isReading else { return }
            cursor.markNotified()
            check(settled: false)
        }
        private func check(settled: Bool) {
            guard isReading else { return }
            let (before, after) = (field.documentContextBeforeInput ?? "", field.documentContextAfterInput ?? "")
            switch cursor.progress(before: before, after: after, settled: settled) {
            case .arrived: step(isIgnored: false)
            case .ignored: step(isIgnored: true)
            case .changed: isReading = false
            case .waiting:
                if !settled { DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) { self.check(settled: true) } }
            }
        }
        private func step(isIgnored: Bool) {
            let (before, after) = (field.documentContextBeforeInput ?? "", field.documentContextAfterInput ?? "")
            guard let step = cursor.requestTowardEnd(before: before, after: after, isIgnored: isIgnored) else {
                isReading = false
                return
            }
            field.adjustTextPosition(byCharacterOffset: step)
        }
        /// 읽기를 멈추고 입력합니다. 이미 다 읽었으면 `false`입니다.
        func stop(typing edits: [KeyboardEdit]) -> Bool {
            guard isReading else { return false }
            isReading = false
            cursorReturn.begin(in: field.identifier, from: cursor, to: start)
            edits.forEach(type)
            return true
        }
        func type(_ edit: KeyboardEdit) { if !cursorReturn.hold(edit) { apply(edit) } }
        private func apply(_ edit: KeyboardEdit) {
            applied.append(edit)
            appliedWhileMoving = appliedWhileMoving || field.moves > 0
            switch edit {
            case .compose(let key): field.insertText(String(key))
            case .insert(let value): field.insertText(value)
            case .delete: field.deleteBackward()
            case .endSyllable: break
            }
        }
    }

    private func wait(_ seconds: TimeInterval) { RunLoop.main.run(until: Date() + seconds) }

    /// 조건이 맞을 때까지 기다립니다. 한도 안에 맞지 않으면 실패합니다.
    private func wait(upTo limit: TimeInterval = 20, until isDone: () -> Bool, line: UInt = #line) {
        let end = Date() + limit
        while !isDone(), Date() < end { wait(0.02) }
        XCTAssertTrue(isDone(), "시간 초과", line: line)
    }

    private let edits: [KeyboardEdit] = [.delete(0), .compose("ㄱ"), .endSyllable, .insert("1"), .insert("[문구]"), .delete(3)]

    /// 읽는 어느 시점에 입력해도 원래 자리에 순서대로 한 번씩 들어가고, 커서가 돌아오기 전에는 넣지 않습니다.
    func testAppliesEditsOnceAfterReturn() {
        let texts = ["첫째 줄\n둘 😊 셋\n끝", "가\n\n\n나", "가나\n가나\n가나", "\n\n가", "\n", "", "한 줄"]
        var readers: [(Reader, String, String)] = []
        var waiting = 0
        for (delay, pending, twice) in [
            (0.01, Field.Pending.old, false), (0.01, .blank, false), (0.01, .guess, false), (0.02, .old, true),
            (0.16, .old, false), (0.35, .blank, false), (0.16, .guess, false), (0.35, .guess, false),
            (0.3, .old, true), (0.3, .guess, true),
        ] {
            for text in texts {
                for place in 0...text.count {
                    // 먼저 알리고 늦게 반영하는 앱에서는 읽기 자체가 글의 끝을 잘못 볼 수 있어, 첫 이동 중에 멈춥니다.
                    for moment in twice && delay > 0.1 ? [0, 0.4] : [0, 0.5, 1.2, 2.6] {
                        let field = Field(text, place)
                        (field.delay, field.pending, field.notifiesTwice) = (delay, pending, twice)
                        let expected = Field(text, place)
                        for edit in edits {
                            switch edit {
                            case .compose(let key): expected.insertText(String(key))
                            case .insert(let value): expected.insertText(value)
                            case .delete: expected.deleteBackward()
                            case .endSyllable: break
                            }
                        }
                        let name = "\(text.debugDescription) \(place) \(delay) \(pending) \(twice) \(moment)"
                        let reader = Reader(field)
                        waiting += 1
                        DispatchQueue.main.asyncAfter(deadline: .now() + delay * moment) {
                            waiting -= 1
                            if reader.stop(typing: self.edits) { readers.append((reader, expected.string, name)) }
                        }
                    }
                }
            }
        }
        wait(until: { waiting == 0 && readers.allSatisfy { !$0.0.cursorReturn.isActive && $0.0.field.moves == 0 } })
        // 끝난 뒤에 같은 입력을 또 넣지 않는지도 봅니다.
        wait(0.5)
        XCTAssertGreaterThan(readers.count, 500)
        for (reader, expected, name) in readers {
            XCTAssertEqual(reader.applied, edits, name)
            XCTAssertEqual(reader.field.string, expected, name)
            // 짐작한 글이 원래 자리와 같은데 앱이 먼저 알리면 구분할 수 없습니다. 앱이 보낸 순서대로 처리해 넣는 자리는 같습니다.
            if !(reader.field.pending == .guess && reader.field.notifiesTwice) {
                XCTAssertFalse(reader.appliedWhileMoving, name)
            }
            XCTAssertFalse(reader.cursorReturn.isActive, name)
        }
    }

    /// 앱이 알리지 않아도 글이 바뀐 것이 보이면 원래 자리에 넣습니다.
    func testAppliesEditsWithoutNotification() {
        let field = Field("첫째 줄\n둘째 줄", 6)
        field.notifies = false
        let reader = Reader(field)
        XCTAssertTrue(reader.stop(typing: [.insert("1"), .insert("2")]))
        wait(until: { !reader.cursorReturn.isActive && field.moves == 0 })
        XCTAssertEqual(field.string, "첫째 줄\n둘12째 줄")
    }

    /// 되돌릴 수 없게 되면 앞서 모은 입력은 버리고, 그 뒤의 입력은 바로 넣습니다.
    func testDropsEditsWhenFieldIsNotSafe() {
        let changes: [(Field) -> Void] = [
            { $0.identifier = UUID() }, { $0.isSecureTextEntry = true }, { $0.selectedText = "둘" },
        ]
        for change in changes {
            for notifies in [true, false] {
                let field = Field("첫째 줄\n둘째 줄", 6)
                field.delay = 0.1
                let reader = Reader(field)
                XCTAssertTrue(reader.stop(typing: [.insert("1"), .delete(0)]))
                change(field)
                if notifies { field.onChange() }
                reader.type(.insert("2"))
                wait(0.4)
                XCTAssertEqual(reader.applied, [.insert("2")])
                XCTAssertFalse(reader.cursorReturn.isActive)
            }
        }
    }

    func testDropsEditsWhenTextChanged() {
        let field = Field("첫째 줄\n둘째 줄", 6)
        field.delay = 0.1
        let reader = Reader(field)
        XCTAssertTrue(reader.stop(typing: [.insert("1")]))
        field.text = Array("다른 글\n바뀐 말")
        wait(until: { !reader.cursorReturn.isActive })
        XCTAssertEqual(reader.applied, [])
        reader.type(.insert("2"))
        XCTAssertEqual(reader.applied, [.insert("2")])
    }

    /// 앱이 2초 넘게 반영하지 않으면 어디에 들어갈지 알 수 없어 버립니다. 뒤늦게 반영돼도 다시 넣지 않습니다.
    func testDropsEditsWhenMoveNeverLands() {
        let fields = [("한 줄", 3), ("첫째 줄\n둘째 줄", 6)].map { Field($0, $1) }
        let readers = fields.map { field -> Reader in
            field.delay = 5
            return Reader(field)
        }
        for reader in readers { XCTAssertTrue(reader.stop(typing: [.insert("1")])) }
        wait(1.8)
        for reader in readers { XCTAssertTrue(reader.cursorReturn.isActive) }
        wait(8.6)
        for (reader, text) in zip(readers, ["한 줄", "첫째 줄\n둘째 줄"]) {
            XCTAssertEqual(reader.applied, [], text)
            XCTAssertEqual(reader.field.string, text)
            XCTAssertFalse(reader.cursorReturn.isActive)
        }
    }

    /// 키보드를 닫으면 입력은 버리고 커서는 되돌립니다. 다시 열어 친 글자는 들어갑니다.
    func testClosingDropsEditsButReturns() {
        let field = Field("첫째 줄\n둘째 줄", 6)
        field.delay = 0.05
        let reader = Reader(field)
        XCTAssertTrue(reader.stop(typing: [.insert("1")]))
        reader.cursorReturn.dropEdits()
        reader.type(.insert("2"))
        wait(until: { !reader.cursorReturn.isActive && field.moves == 0 })
        XCTAssertEqual(reader.applied, [.insert("2")])
        XCTAssertEqual(field.string, "첫째 줄\n둘2째 줄")
    }
}
