import ReplyKeyboardUI
import SwiftUI
import UIKit

final class KeyboardViewController: UIInputViewController {
    private let primary = UIColor(red: 74 / 255, green: 47 / 255, blue: 232 / 255, alpha: 1)
    private let sampleReply = "소중한 리뷰 감사합니다. 앞으로도 만족하실 수 있도록 노력하겠습니다."
    private let keyboard = UIStackView()
    private let reviewBar = UIHostingController(rootView: AnyView(EmptyView()))
    private var generationHost: UIHostingController<ReplyGenerationView>?
    private var ratingPicker: UIViewController?
    private var height: NSLayoutConstraint?
    private var writingReply = false
    private var review = ""
    private var rating: Int?
    private var notice: String?
    private var noticeTimer: Timer?
    private var composer = HangulComposer()
    private var composingDocument: UUID?
    private var lastEdit = Date.distantPast
    private var shifted = false
    private var numbers = false
    private lazy var nextKey: UIButton = {
        let key = button("🌐")
        key.accessibilityLabel = "다음 키보드"
        key.addTarget(self, action: #selector(handleInputModeList(from:with:)), for: .allTouchEvents)
        return key
    }()

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .clear // 시스템 키보드 배경과 이어지게 합니다.
        keyboard.axis = .vertical
        keyboard.spacing = 6
        keyboard.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(keyboard)
        let height = view.heightAnchor.constraint(equalToConstant: 254)
        height.priority = .defaultHigh
        self.height = height
        NSLayoutConstraint.activate([
            height,
            keyboard.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 6),
            keyboard.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -6),
            keyboard.heightAnchor.constraint(equalToConstant: 238),
            keyboard.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor, constant: -8),
        ])
        setUpReviewBar()
        renderKeys()
    }

    override func viewWillLayoutSubviews() {
        super.viewWillLayoutSubviews()
        // iOS가 지구본을 직접 보여 주는 기종에서는 겹치지 않게 숨깁니다.
        nextKey.isHidden = !needsInputModeSwitchKey
    }

    override func viewWillDisappear(_ animated: Bool) {
        finishComposition()
        resetReview()
        closeGeneration()
        super.viewWillDisappear(animated)
    }

    // The host can report our own edits here, a moment late. Later changes are the user's.
    // Raise the 0.5s threshold if a slow host splits syllables on a device.
    override func textDidChange(_ textInput: UITextInput?) {
        super.textDidChange(textInput)
        if Date().timeIntervalSince(lastEdit) > 0.5 { finishComposition() }
    }

    private func setUpReviewBar() {
        let bar: UIView = reviewBar.view
        bar.backgroundColor = .clear
        bar.isHidden = true
        bar.translatesAutoresizingMaskIntoConstraints = false
        addChild(reviewBar)
        view.addSubview(bar)
        NSLayoutConstraint.activate([
            bar.bottomAnchor.constraint(equalTo: keyboard.topAnchor, constant: 49),
            bar.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            bar.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            bar.heightAnchor.constraint(equalToConstant: 99),
        ])
        reviewBar.didMove(toParent: self)
    }

    // 시스템은 바뀐 높이를 조금 늦게 반영합니다. 그 사이 키가 어긋나지 않도록 자판은 아래에 고정하고 첫 줄만 바꿉니다.
    private func showReviewBar(_ shows: Bool) {
        writingReply = shows
        reviewBar.view.isHidden = !shows
        keyboard.arrangedSubviews.first?.alpha = shows ? 0 : 1
        height?.constant = shows ? 296 : 254
        renderReviewBar()
    }

    private func renderReviewBar() {
        reviewBar.rootView = AnyView(
            ReviewToolbar(
                review: review, rating: rating, picking: ratingPicker != nil, notice: notice,
                onBack: { [weak self] in self?.resetReview() },
                onPaste: { [weak self] in self?.pasteReview() },
                onRating: { [weak self] in self?.showRatingPicker() },
                onTone: { [weak self] in self?.showGeneration($0) }
            ).ignoresSafeArea()
        )
    }

    private func showGeneration(_ name: String) {
        guard generationHost == nil, !review.isEmpty, let tone = ReplyTone(rawValue: name) else { return }
        finishComposition()
        numbers = false
        shifted = false
        let panel = ReplyGenerationView(
            example: ReviewExample(review: review, rating: rating),
            tone: tone, showsGlobe: needsInputModeSwitchKey,
            onBack: { [weak self] in self?.closeGeneration() },
            onInsert: { [weak self] text in
                self?.insert(text)
                self?.resetReview()
            },
            onKey: { [weak self] in self?.handleKey($0) },
            onHeight: { [weak self] in self?.height?.constant = $0 },
            onGenerate: { [weak self] in
                self?.closeGeneration()
                self?.showReviewBar(true)
            }
        )
        let host = UIHostingController(rootView: panel)
        generationHost = host
        reviewBar.view.isHidden = true
        keyboard.isHidden = true
        addChild(host)
        host.view.translatesAutoresizingMaskIntoConstraints = false
        host.view.backgroundColor = .clear
        view.addSubview(host.view)
        NSLayoutConstraint.activate([
            host.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            host.view.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            host.view.topAnchor.constraint(equalTo: view.topAnchor),
            host.view.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])
        host.didMove(toParent: self)
    }

    private func closeGeneration() {
        guard let host = generationHost else { return }
        host.willMove(toParent: nil)
        host.view.removeFromSuperview()
        host.removeFromParent()
        generationHost = nil
        showReviewBar(writingReply)
        keyboard.isHidden = false
        renderKeys()
    }

    private func handleKey(_ key: KeyboardKey) {
        switch key {
        case .character(let character): type(character)
        case .delete: deleteKey()
        case .space: insert(" ")
        case .enter: insert("\n")
        case .number:
            finishComposition()
            resetReview()
            numbers = true
            closeGeneration()
        case .emoji, .nextKeyboard: advanceToNextInputMode()
        case .shift: break // KoreanKeys에서 변환한 문자를 받습니다.
        }
    }

    private func renderKeys() {
        keyboard.arrangedSubviews.forEach { $0.removeFromSuperview() }

        let write = button("답글 자동 생성") { [weak self] in self?.showReviewBar(true) }
        let reply = button("예시 답글 넣기", emphasized: true) { [weak self] in
            guard let self else { return }
            self.insert(self.sampleReply)
        }
        addRow([write, reply])
        keyboard.arrangedSubviews.first?.alpha = writingReply ? 0 : 1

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
        addRow([mode, nextKey, space, enter], equalWidths: false)
        // 지구본을 숨기면 그 자리는 스페이스가 차지합니다.
        for key in [mode, nextKey, enter] {
            let width = key.widthAnchor.constraint(equalTo: keyboard.widthAnchor, multiplier: 0.19)
            width.priority = .defaultHigh
            width.isActive = true
        }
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
        row.distribution = equalWidths ? .fillEqually : .fill
        keyboard.addArrangedSubview(row)
        if let first = keyboard.arrangedSubviews.first, first !== row {
            row.heightAnchor.constraint(equalTo: first.heightAnchor).isActive = true
        }
    }

    private func pasteReview() {
        // Clipboard access is triggered only by the paste button.
        guard hasFullAccess else {
            showNotice("전체 접근 필요")
            return
        }
        guard let text = UIPasteboard.general.string?.trimmingCharacters(in: .whitespacesAndNewlines),
              !text.isEmpty else {
            showNotice("리뷰를 먼저 복사해 주세요")
            return
        }
        guard text.count >= 5 else {
            showNotice("리뷰 내용을 복사해 주세요")
            return
        }
        review = String(text.prefix(1000))
        if text.count > 1000 {
            showNotice("앞 1,000자만 사용해요")
        } else {
            clearNotice()
        }
    }

    private func showNotice(_ message: String) {
        clearNotice()
        notice = message
        renderReviewBar()
        UIAccessibility.post(notification: .announcement, argument: message)
        noticeTimer = Timer.scheduledTimer(withTimeInterval: 2, repeats: false) { [weak self] _ in
            self?.clearNotice()
        }
    }

    private func clearNotice() {
        noticeTimer?.invalidate()
        noticeTimer = nil
        notice = nil
        renderReviewBar()
    }

    private func showRatingPicker() {
        guard ratingPicker == nil else { return }
        let picker = UIHostingController(
            rootView: RatingPicker(
                rating: rating,
                onSelect: { [weak self] value in
                    self?.rating = value
                    self?.closeRatingPicker()
                },
                onClose: { [weak self] in self?.closeRatingPicker() }
            ).ignoresSafeArea()
        )
        picker.view.backgroundColor = .clear
        picker.view.accessibilityViewIsModal = true
        picker.view.frame = view.bounds
        picker.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        addChild(picker)
        view.addSubview(picker.view)
        picker.didMove(toParent: self)
        ratingPicker = picker
        renderReviewBar()
    }

    private func closeRatingPicker() {
        ratingPicker?.willMove(toParent: nil)
        ratingPicker?.view.removeFromSuperview()
        ratingPicker?.removeFromParent()
        ratingPicker = nil
        renderReviewBar()
    }

    private func resetReview() {
        guard writingReply else { return }
        review = ""
        rating = nil
        clearNotice()
        closeRatingPicker()
        showReviewBar(false)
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
