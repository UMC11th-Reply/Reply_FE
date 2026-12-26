import UIKit

final class KeyboardViewController: UIInputViewController {
    private let primary = UIColor(red: 74 / 255, green: 47 / 255, blue: 232 / 255, alpha: 1)
    private let sampleReply = "소중한 리뷰 감사합니다. 앞으로도 만족하실 수 있도록 노력하겠습니다."
    private let keyboard = UIStackView()
    private var pasteButton: UIButton?
    private var composer = HangulComposer()
    private var composingDocument: UUID?
    private var lastEdit = Date.distantPast
    private var shifted = false
    private var numbers = false

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemGray5
        keyboard.axis = .vertical
        keyboard.spacing = 6
        keyboard.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(keyboard)
        let height = view.heightAnchor.constraint(equalToConstant: 254)
        height.priority = .defaultHigh
        NSLayoutConstraint.activate([
            height,
            keyboard.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 6),
            keyboard.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -6),
            keyboard.topAnchor.constraint(equalTo: view.topAnchor, constant: 8),
            keyboard.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -8),
        ])
        renderKeys()
    }

    override func viewWillDisappear(_ animated: Bool) {
        finishComposition()
        pasteButton?.setTitle("리뷰 붙여넣기", for: .normal)
        super.viewWillDisappear(animated)
    }

    // The host can report our own edits here, a moment late. Later changes are the user's.
    // Raise the 0.5s threshold if a slow host splits syllables on a device.
    override func textDidChange(_ textInput: UITextInput?) {
        super.textDidChange(textInput)
        if Date().timeIntervalSince(lastEdit) > 0.5 { finishComposition() }
    }

    private func renderKeys() {
        let pasteTitle = pasteButton?.title(for: .normal) ?? "리뷰 붙여넣기"
        keyboard.arrangedSubviews.forEach { $0.removeFromSuperview() }

        let paste = button(pasteTitle) { [weak self] in self?.pasteReview() }
        let reply = button("예시 답글 넣기", emphasized: true) { [weak self] in
            guard let self else { return }
            self.insert(self.sampleReply)
        }
        pasteButton = paste
        addRow([paste, reply])

        let rows = numbers ? ["1234567890", "-/:;()₩&@", ".,?!'\""] : hangulRows
        for (index, characters) in rows.enumerated() {
            var keys = characters.map { character in
                button(String(character)) { [weak self] in self?.type(character) }
            }
            if index == rows.count - 1 {
                if !numbers {
                    let shift = button(shifted ? "⬆" : "⇧") { [weak self] in
                        guard let self else { return }
                        self.shifted.toggle()
                        self.renderKeys()
                    }
                    shift.accessibilityLabel = "Shift"
                    keys.insert(shift, at: 0)
                }
                let delete = button("⌫") { [weak self] in self?.deleteKey() }
                delete.accessibilityLabel = "지우기"
                keys.append(delete)
            }
            addRow(keys)
        }

        let mode = button(numbers ? "한글" : "123") { [weak self] in
            guard let self else { return }
            self.finishComposition()
            self.shifted = false
            self.numbers.toggle()
            self.renderKeys()
        }
        let space = button("스페이스") { [weak self] in self?.insert(" ") }
        let enter = button("↵") { [weak self] in self?.insert("\n") }
        enter.accessibilityLabel = "줄 바꿈"
        let next = button("🌐")
        next.accessibilityLabel = "다음 키보드"
        next.addTarget(self, action: #selector(handleInputModeList(from:with:)), for: .allTouchEvents)
        addRow([mode, next, space, enter], equalWidths: false)
        space.widthAnchor.constraint(greaterThanOrEqualTo: keyboard.widthAnchor, multiplier: 0.40).isActive = true
    }

    private var hangulRows: [String] {
        shifted ? ["ㅃㅉㄸㄲㅆㅛㅕㅑㅒㅖ", "ㅁㄴㅇㄹㅎㅗㅓㅏㅣ", "ㅋㅌㅊㅍㅠㅜㅡ"]
            : ["ㅂㅈㄷㄱㅅㅛㅕㅑㅐㅔ", "ㅁㄴㅇㄹㅎㅗㅓㅏㅣ", "ㅋㅌㅊㅍㅠㅜㅡ"]
    }

    private func button(_ title: String, emphasized: Bool = false, action: (() -> Void)? = nil) -> UIButton {
        let key = UIButton(type: .system)
        key.setTitle(title, for: .normal)
        key.titleLabel?.font = .systemFont(ofSize: 15, weight: .semibold)
        key.titleLabel?.lineBreakMode = .byTruncatingTail
        key.setTitleColor(emphasized ? .white : .label, for: .normal)
        key.backgroundColor = emphasized ? primary : .systemBackground
        key.layer.cornerRadius = 7
        if let action {
            key.addAction(UIAction { _ in action() }, for: .touchUpInside)
        }
        return key
    }

    private func addRow(_ keys: [UIButton], equalWidths: Bool = true) {
        let row = UIStackView(arrangedSubviews: keys)
        row.spacing = 4
        row.distribution = equalWidths ? .fillEqually : .fillProportionally
        keyboard.addArrangedSubview(row)
        if let first = keyboard.arrangedSubviews.first, first !== row {
            row.heightAnchor.constraint(equalTo: first.heightAnchor).isActive = true
        }
    }

    private func pasteReview() {
        // Clipboard access is triggered only by the paste button.
        guard hasFullAccess else {
            pasteButton?.setTitle("전체 접근 필요", for: .normal)
            return
        }
        guard let review = UIPasteboard.general.string?.trimmingCharacters(in: .whitespacesAndNewlines),
              !review.isEmpty else {
            pasteButton?.setTitle("복사한 리뷰가 없어요", for: .normal)
            return
        }
        pasteButton?.setTitle("리뷰 붙여넣음", for: .normal)
    }

    private func type(_ key: Character) {
        if numbers {
            insert(String(key))
            return
        }
        let proxy = textDocumentProxy
        if composingDocument != proxy.documentIdentifier { finishComposition() }
        let previous = composer.text
        let completed = composer.append(key)
        composingDocument = proxy.documentIdentifier
        replace(previous, with: completed + composer.text, in: proxy)
        if shifted {
            shifted = false
            renderKeys()
        }
    }

    private func deleteKey() {
        let proxy = textDocumentProxy
        if composingDocument != proxy.documentIdentifier { finishComposition() }
        let previous = composer.text
        if previous.isEmpty {
            proxy.deleteBackward()
        } else {
            composer.deleteLastKey()
            replace(previous, with: composer.text, in: proxy)
        }
    }

    // Marked text hides cursor moves from the keyboard, so the syllable is rewritten instead.
    private func replace(_ previous: String, with text: String, in proxy: UITextDocumentProxy) {
        if !previous.isEmpty { proxy.deleteBackward() }
        if !text.isEmpty { proxy.insertText(text) }
        lastEdit = Date()
    }

    private func finishComposition() {
        composer = HangulComposer()
        composingDocument = nil
    }

    private func insert(_ value: String) {
        finishComposition()
        textDocumentProxy.insertText(value)
    }
}
