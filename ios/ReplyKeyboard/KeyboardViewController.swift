import Network
import ReplyKeyboardUI
import SwiftUI
import UIKit

final class KeyboardViewController: UIInputViewController {
    private enum Screen {
        case main, review
        case phrases(UUID?)
        case generation(ReplyGeneration)

        var showsKeys: Bool {
            switch self {
            case .main, .review: return true
            case .phrases: return false
            case .generation(let flow): return flow.showsKeys
            }
        }

        var toolbarHeight: CGFloat {
            switch self {
            case .main, .phrases: return 42
            case .review: return 87
            case .generation(let flow):
                if flow.editing != nil { return 315 }
                return flow.showsKeys ? 117 : 270
            }
        }
    }

    // 화면이 사라지기 전에 새 컨트롤러가 연결될 수 있어 변경 시점에 메모리에만 보관합니다.
    private struct Draft {
        let document: UUID
        let review: String
        let rating: Int?
        let flow: ReplyGeneration?
    }

    private static var draft: Draft?
    private static weak var draftOwner: KeyboardViewController?
    private static var expiry: Timer?
    private var visible = false
    private var activeDocument: UUID?
    private var ai = KeyboardAIRequest()
    private var pendingRequest: Task<Void, Never>?
    private var pathMonitor: NWPathMonitor?
    private var online = true

    private var unavailableReason: String? {
        ai.unavailableReason(hasAccess: hasFullAccess, online: online)
    }

    private var showsDraft: Bool {
        switch screen {
        case .main: return draftRead != nil || conversion.phase != .idle
        case .phrases: return false
        case .review, .generation: return true
        }
    }

    private func rememberDraft() {
        guard visible, let document = activeDocument, currentDocument == document else { return }
        Self.expiry?.invalidate()
        Self.expiry = nil
        Self.draftOwner = self
        let flow: ReplyGeneration?
        switch screen {
        case .main, .phrases:
            Self.draft = nil
            return
        case .review: flow = nil
        case .generation(let current): flow = current
        }
        Self.draft = Draft(document: document, review: review, rating: rating, flow: flow)
    }

    private func scheduleDraftExpiry() {
        // 새 키보드가 먼저 열린 경우 이전 컨트롤러의 종료 이벤트는 무시합니다.
        guard Self.draftOwner === self, Self.draft != nil, Self.expiry == nil else { return }
        Self.expiry = Timer.scheduledTimer(withTimeInterval: 30, repeats: false) { _ in
            MainActor.assumeIsolated {
                Self.draft = nil
                Self.expiry = nil
            }
        }
    }

    private let keys = KeyboardKeysView()
    private let toolbar = UIHostingController(rootView: AnyView(EmptyView()))
    private var noticeCardExtraHeight: CGFloat = 0
    private var toolbarHeight: NSLayoutConstraint?
    private var toolbarBottom: NSLayoutConstraint?
    private var height: NSLayoutConstraint?
    private var ratingPicker: UIViewController?
    private struct DraftRead {
        let document: UUID
        let result: String?
        let start: (before: String, after: String)
        var parts: [String] = []
        var cursor = DraftCursor()
        /// 글의 맨 앞에서 읽기를 마칠 자리까지의 거리입니다. 맨 앞까지 읽은 뒤에 정해집니다.
        var returnOffset: Int?
    }

    private var draftRead: DraftRead?
    private var readTimer: Timer?
    private lazy var cursorMover = CursorMover(
        proxy: { [unowned self] in textDocumentProxy }, document: { [unowned self] in currentDocument }
    )
    private var settleTimer: Timer?
    private lazy var cursorReturn = CursorReturn(
        proxy: { [unowned self] in textDocumentProxy }, document: { [unowned self] in currentDocument },
        apply: { [unowned self] in apply($0) }
    )
    private var conversion = PoliteConversion()
    private var conversionHeight: CGFloat = 54
    private var screen = Screen.main
    private var review = ""
    private var rating: Int?
    private let hasRepliesLeft = true // 예시 값입니다. 서버 API가 생기면 이번 달에 남은 답글이 있는지로 바꿉니다.
    private let personalAvailable = true // 예시 값입니다. 서버와 연동하면 말투 조회 응답의 personalAvailable을 그대로 씁니다.
    private var tones: [ReplyTone] { ReplyTone.available(personalAvailable: personalAvailable) }
    private var notice: String?
    private var noticeTimer: Timer?
    private var composer = HangulComposer()
    private var composingDocument: UUID?
    private var hostReportsText = false
    private var textAfterCursor = ""
    private var lastEdit = Date.distantPast
    private var typedOnPage = false

    override func loadView() {
        inputView = ClickingInputView(frame: .zero, inputViewStyle: .keyboard)
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .clear // 시스템 키보드 배경과 이어지게 합니다.
        setUpToolbar()
        setUpKeys()
        let height = view.heightAnchor.constraint(equalToConstant: 0)
        height.priority = .defaultHigh
        height.isActive = true
        self.height = height
        updateHeight()
    }

    // 입력창 연결이 해제되는 순간에는 nonnull 선언과 달리 nil이 전달될 수 있습니다.
    private var currentDocument: UUID? {
        (textDocumentProxy as? NSObject)?.value(forKey: #keyPath(UITextDocumentProxy.documentIdentifier)) as? UUID
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        observeNetwork()
        visible = true
        // 진동은 클릭음처럼 전체 접근을 허용해야 납니다.
        keys.allowsHaptics = hasFullAccess
        ai.signedIn = LoginTokenStore.read().tokens != nil
        restoreDraft()
    }

    private func restoreDraft() {
        guard let document = currentDocument else {
            // 어느 입력창인지 모르는 동안에는 이전 리뷰와 답글을 보여 주지 않습니다. 확인되면 다시 시도합니다.
            activeDocument = nil
            returnToMain()
            return
        }
        activeDocument = document
        // 확장이 일시 중지되면 타이머 콜백보다 복원 요청이 먼저 올 수 있습니다.
        if let expiry = Self.expiry, expiry.fireDate <= Date() {
            Self.draft = nil
        }
        guard let draft = Self.draft,
              DraftRestore.allows(
                saved: draft.document, current: document, secure: textDocumentProxy.isSecureTextEntry == true
              ) else {
            returnToMain()
            return
        }
        rating = draft.rating
        review = draft.review
        if let flow = draft.flow {
            show(.generation(flow))
        } else {
            show(.review)
        }
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        checkDocument()
    }

    /// 입력창이 바뀌었거나 알 수 없게 되면 이전 리뷰와 답글을 숨깁니다.
    private func checkDocument() {
        if visible, let document = currentDocument {
            if activeDocument == nil {
                restoreDraft()
            } else if activeDocument != document {
                activeDocument = document
                returnToMain()
            } else if showsDraft, textDocumentProxy.isSecureTextEntry == true {
                returnToMain()
            }
        } else if visible, activeDocument != nil, showsDraft {
            // 키보드가 열린 채 입력창을 알 수 없게 되면 내린 것처럼 숨기고, 30초 안에 같은 문서로 돌아오면 복원합니다.
            scheduleDraftExpiry()
            activeDocument = nil
            returnToMain()
        }
    }

    override func viewWillLayoutSubviews() {
        super.viewWillLayoutSubviews()
        // iOS가 지구본을 직접 보여 주는 기종에서는 겹치지 않게 숨깁니다.
        if keys.showsGlobe != needsInputModeSwitchKey {
            keys.showsGlobe = needsInputModeSwitchKey
            if !screen.showsKeys || conversion.longResult != nil { renderToolbar() }
        }
        updateHeight()
    }

    override func viewWillDisappear(_ animated: Bool) {
        cursorMover.reset()
        cancelDraftRead()
        conversion.reset()
        visible = false
        stopObservingNetwork()
        cancelRequest()
        scheduleDraftExpiry()
        finishComposition()
        keys.cancelPresses()
        cursorReturn.dropEdits()
        clearNotice()
        closeRatingPicker()
        toolbar.rootView = AnyView(EmptyView())
        super.viewWillDisappear(animated)
    }

    // The host can report our own edits here, a moment late. Later changes are the user's.
    // Raise the 0.5s threshold if a slow host splits syllables on a device.
    override func textDidChange(_ textInput: UITextInput?) {
        super.textDidChange(textInput)
        checkDocument()
        cursorReturn.textDidChange()
        if draftRead != nil {
            draftRead?.cursor.markNotified()
            continueDraftRead()
            return
        }
        // 커서가 돌아오며 온 알림으로, 기다리는 입력의 음절을 끊지 않습니다.
        if cursorReturn.isActive { return }
        cursorMover.textDidChange()
        if Date().timeIntervalSince(lastEdit) > 0.5 { finishComposition() }
    }

    // MARK: 화면

    private func configureGlobe(_ button: UIButton) {
        button.addTarget(self, action: #selector(handleInputModeList(from:with:)), for: .allTouchEvents)
    }

    private func setUpKeys() {
        keys.onKey = { [weak self] key, repeats in self?.press(key, repeats: repeats) }
        // 클릭음은 전체 접근을 허용한 키보드만 낼 수 있습니다. 소리를 끈 설정은 시스템이 알아서 따릅니다.
        keys.onClick = { [weak self] in
            if self?.hasFullAccess == true { UIDevice.current.playInputClick() }
        }
        keys.onCursorStart = { [weak self] point in self?.startMovingCursor(at: point) ?? false }
        keys.onCursorMove = { [weak self] point, time in self?.cursorMover.move(to: point, at: time) }
        keys.onCursorCancel = { [weak self] in self?.cursorMover.stop() }
        configureGlobe(keys.globe)
        // 누른 글자를 크게 보여 주는 말풍선이 툴바 위에 그려지도록 툴바보다 나중에 추가합니다.
        keys.frame = view.bounds
        keys.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        view.addSubview(keys)
    }

    private func setUpToolbar() {
        let bar: UIView = toolbar.view
        bar.backgroundColor = .clear
        bar.translatesAutoresizingMaskIntoConstraints = false
        addChild(toolbar)
        view.addSubview(bar)
        let height = bar.heightAnchor.constraint(equalToConstant: 0)
        // 시스템은 바뀐 높이를 조금 늦게 반영합니다. 그 사이에도 어긋나지 않도록 자판과 툴바를 아래쪽부터 놓습니다.
        let bottom = bar.bottomAnchor.constraint(equalTo: view.safeAreaLayoutGuide.bottomAnchor)
        NSLayoutConstraint.activate([
            height,
            bottom,
            bar.leadingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor),
            bar.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.trailingAnchor),
        ])
        toolbarHeight = height
        toolbarBottom = bottom
        toolbar.didMove(toParent: self)
    }

    private func updateHeight() {
        let expanded = conversion.longResult != nil
        let showsKeys = screen.showsKeys && !expanded
        keys.isHidden = !showsKeys
        let globeHeight: CGFloat = !showsKeys && needsInputModeSwitchKey ? 40 : 0
        var barHeight = conversion.phase == .idle
            ? screen.toolbarHeight + noticeCardExtraHeight
            : conversionHeight + (expanded ? 220 : 0)
        let keysHeight = showsKeys ? keys.keysHeight : 0
        // 기본 문구는 지구본 줄까지 자판 자리에 넣어, 열고 닫아도 키보드 높이가 바뀌지 않습니다.
        if case .phrases = screen { barHeight += keys.keysHeight - globeHeight }
        toolbarHeight?.constant = barHeight + globeHeight
        toolbarBottom?.constant = -keysHeight
        height?.constant = barHeight + globeHeight + keysHeight
    }

    private func show(_ screen: Screen) {
        cancelRequest()
        if !screen.showsKeys { keys.cancelPresses() }
        // 커서 이동이 반영되기를 기다리던 정중 변환이 새 화면 위에 뒤늦게 나타나지 않게 합니다.
        keys.stopMovingCursor()
        cancelDraftRead()
        noticeCardExtraHeight = 0
        self.screen = screen
        rememberDraft()
        updateHeight()
        renderToolbar()
        if case .generation(let flow) = screen, case .preparing = flow.phase {
            startRequest(in: flow.document)
        }
    }

    private func renderToolbar() {
        // 두 줄 안내는 자판 첫 줄에 걸치므로 보이는 동안만 자판을 툴바 뒤에 그립니다. 터치 순서는 바뀌지 않습니다.
        keys.layer.zPosition = notice?.contains("\n") == true ? -1 : 0
        if conversion.phase != .idle {
            toolbar.rootView = AnyView(
                PoliteConversionView(
                    flow: conversion,
                    showsGlobe: needsInputModeSwitchKey,
                    onBack: { [weak self] in self?.returnToMain() },
                    onRefresh: { [weak self] in self?.refreshConversion() },
                    onApply: { [weak self] in self?.insertConversion() },
                    configureGlobe: { [weak self] in self?.configureGlobe($0) },
                    onHeight: { [weak self] value in
                        guard let self, self.conversion.phase != .idle else { return }
                        self.conversionHeight = value
                        self.updateHeight()
                    }
                ).ignoresSafeArea().overlay(alignment: .bottom) { NoticeToast(notice) }
            )
            updateHeight()
            return
        }
        switch screen {
        case .main:
            toolbar.rootView = AnyView(
                MainToolbar(
                    notice: notice,
                    onGenerate: { [weak self] in self?.show(.review) },
                    onPhrases: { [weak self] in self?.openPhrases() },
                    onConvert: { [weak self] in self?.startConversion() },
                    conversionUnavailable: unavailableReason,
                    onNotice: { [weak self] in self?.showNotice($0) }
                ).ignoresSafeArea()
            )
        case .phrases:
            toolbar.rootView = AnyView(
                PhraseListView(
                    tabs: PhraseTabs(PhraseCategory.defaults), notice: notice,
                    onBack: { [weak self] in self?.returnToMain() },
                    onInsert: { [weak self] in self?.insertPhrase($0) },
                    onNotice: { [weak self] in self?.showNotice($0) },
                    configureGlobe: needsInputModeSwitchKey
                        ? { [weak self] button in self?.configureGlobe(button) } : nil
                ).ignoresSafeArea()
            )
        case .review:
            toolbar.rootView = AnyView(
                ReviewToolbar(
                    review: review, rating: rating, picking: ratingPicker != nil, tones: tones, notice: notice,
                    onBack: { [weak self] in self?.returnToMain() },
                    onPaste: { [weak self] in self?.pasteReview() },
                    onRating: { [weak self] in self?.showRatingPicker() },
                    onTone: { [weak self] in self?.startGeneration($0) }
                ).ignoresSafeArea()
            )
        case .generation(let flow):
            let globe: ((UIButton) -> Void)? = !flow.showsKeys && needsInputModeSwitchKey
                ? { [weak self] button in self?.configureGlobe(button) } : nil
            toolbar.rootView = AnyView(
                ReplyGenerationView(
                    flow: flow, tones: tones,
                    onBack: { [weak self] in self?.show(.review) },
                    onTone: { [weak self] in self?.changeTone($0) },
                    onInsert: { [weak self] in self?.insertCandidate($0) },
                    onEdit: { [weak self] action in
                        guard let self, case .generation(var current) = self.screen,
                              self.currentDocument == current.document else { return }
                        current.edit(action)
                        self.show(.generation(current))
                    },
                    configureGlobe: globe,
                    onNoticeHeight: { [weak self] height in
                        guard let self, case .generation(let current) = self.screen,
                              current.showsKeys, !current.notices.isEmpty else { return }
                        // 기본 두 줄(70pt)을 넘으면 네 줄과 공지 표시까지 확장하고, 나머지는 스크롤합니다.
                        self.noticeCardExtraHeight = min(68, max(0, ceil(height) - 70))
                        self.updateHeight()
                    }
                ).ignoresSafeArea()
                .overlay(alignment: .bottom) { NoticeToast(notice) }
            )
        }
    }

    private func openPhrases() {
        finishComposition()
        clearNotice()
        show(.phrases(currentDocument))
    }

    private func insertPhrase(_ phrase: String) {
        guard case .phrases(let document) = screen else { return }
        returnToMain()
        // 식별자가 둘 다 없는 경우에도 같은 입력창이라고 판단하지 않습니다.
        guard visible, let document, currentDocument == document,
              textDocumentProxy.isSecureTextEntry != true else { return }
        insert(phrase)
    }

    private func startGeneration(_ tone: ReplyTone) {
        guard let document = currentDocument, !review.isEmpty, tones.contains(tone), checkRepliesLeft() else { return }
        finishComposition()
        clearNotice()
        showPage(.korean)
        let example = ReviewExample(review: review, rating: rating)
        let notices = ReplyNotice.matching(review)
        show(.generation(ReplyGeneration(example, tone: tone, document: document, notices: notices)))
    }

    private func changeTone(_ tone: ReplyTone) {
        guard tones.contains(tone), case .generation(var flow) = screen else { return }
        flow.generate(tone)
        show(.generation(flow))
    }

    private func insertCandidate(_ reply: String) {
        guard visible, textDocumentProxy.isSecureTextEntry != true, case .generation(let flow) = screen,
              let document = currentDocument, flow.contains(reply, in: document) else { return }
        returnToMain()
        insert(reply)
    }

    /// 메인 툴바와 한글 자판으로 돌아가고, 입력하던 리뷰와 별점을 비웁니다.
    private func returnToMain() {
        cancelDraftRead()
        conversion.reset()
        conversionHeight = 54
        finishComposition()
        keys.cancelPresses()
        keys.shifted = false
        showPage(.korean)
        review = ""
        rating = nil
        clearNotice()
        closeRatingPicker()
        show(.main)
    }

    private func showNotice(_ message: String) {
        clearNotice()
        notice = message
        renderToolbar()
        UIAccessibility.post(notification: .announcement, argument: message)
        noticeTimer = Timer.scheduledTimer(withTimeInterval: 2, repeats: false) { [weak self] _ in
            self?.clearNotice()
        }
    }

    private func clearNotice() {
        noticeTimer?.invalidate()
        noticeTimer = nil
        guard notice != nil else { return }
        notice = nil
        renderToolbar()
    }

    // MARK: 리뷰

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
        rememberDraft()
        clearNotice()
        if text.count > 1000 { showNotice("앞 1,000자만 사용해요") } else { renderToolbar() }
    }

    private func checkRepliesLeft() -> Bool {
        if !hasRepliesLeft {
            showNotice("이번 달 무료 AI 답글을 다 썼어요.\n기본 문구를 사용하거나, 앱에서 충전해 주세요")
        }
        return hasRepliesLeft
    }

    private func showRatingPicker() {
        guard ratingPicker == nil else { return }
        // 지우기를 누른 채 창을 열어도 창 뒤에서 계속 지우지 않습니다.
        keys.cancelPresses()
        let picker = UIHostingController(
            rootView: RatingPicker(
                rating: rating,
                onSelect: { [weak self] value in
                    self?.rating = value
                    self?.rememberDraft()
                    self?.closeRatingPicker()
                },
                onClose: { [weak self] in self?.closeRatingPicker() }
            ).ignoresSafeArea()
        )
        picker.view.backgroundColor = .clear
        let overlay = RatingPickerOverlay(picker: picker.view, globe: keys.globe)
        overlay.frame = view.bounds
        overlay.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        addChild(picker)
        view.addSubview(overlay)
        picker.didMove(toParent: self)
        ratingPicker = picker
        renderToolbar()
    }

    private func closeRatingPicker() {
        guard let picker = ratingPicker else { return }
        picker.willMove(toParent: nil)
        picker.view.superview?.removeFromSuperview()
        picker.removeFromParent()
        ratingPicker = nil
        renderToolbar()
    }

    // MARK: 입력

    private func press(_ key: KeyboardKey, repeats: Int) {
        if draftRead != nil || conversion.phase != .idle { returnToMain() }
        cursorMover.stop()
        switch key {
        case .character(let character): type(character)
        case .delete: edit(.delete(repeats))
        case .space:
            insert(" ")
            // iOS 기본 자판처럼 숫자나 기호를 쓴 뒤 띄어쓰면 한글로 돌아갑니다.
            if typedOnPage { showPage(.korean) }
        case .enter: insert("\n")
        case .shift: keys.shifted.toggle()
        case .korean: showPage(.korean)
        case .number: showPage(.number)
        case .symbol: showPage(.symbol)
        case .emoji: showPage(.emoji)
        // 보통은 지구본 버튼이 받습니다. 키보드 높이가 막 바뀌어 자판이 대신 받은 터치만 여기로 옵니다.
        case .nextKeyboard: advanceToNextInputMode()
        case .category: break // 자판이 이모지 목록을 옮깁니다.
        }
    }

    /// 문서를 고치는 입력은 모두 여기를 거칩니다. 정중 변환이 옮긴 커서가 돌아오기 전이면 돌아온 뒤에 차례로 넣습니다.
    private func edit(_ edit: KeyboardEdit) {
        if !cursorReturn.hold(edit) { apply(edit) }
    }

    private func apply(_ edit: KeyboardEdit) {
        switch edit {
        case .compose(let key): compose(key)
        case .insert(let value):
            endSyllable()
            textDocumentProxy.insertText(value)
        case .delete(let repeats): repeats > KeyboardKeysView.characterRepeats ? deleteWords() : deleteKey()
        case .endSyllable: endSyllable()
        }
    }

    private func showPage(_ page: KeyboardPage) {
        if page != .korean || keys.page != .korean { finishComposition() }
        keys.page = page
        keys.shifted = false
        typedOnPage = false
    }

    private func type(_ key: Character) {
        guard keys.page == .korean else {
            insert(String(key))
            typedOnPage = true
            // iOS 기본 자판처럼 작은따옴표를 넣으면 한글로 돌아갑니다.
            if key == "'" { showPage(.korean) }
            return
        }
        // 한글로 돌아가기 전에 누른 숫자나 기호는 조합하지 않고 그대로 넣습니다.
        guard HangulComposer.accepts(key) else {
            insert(String(key))
            return
        }
        edit(.compose(key))
        if !keys.holdsShift { keys.shifted = false }
    }

    private func compose(_ key: Character) {
        let proxy = textDocumentProxy
        checkComposition()
        let previous = composer.text
        let completed = composer.append(key)
        composingDocument = proxy.documentIdentifier
        replace(previous, with: completed + composer.text, in: proxy)
    }

    private func deleteKey() {
        let proxy = textDocumentProxy
        checkComposition()
        let previous = composer.text
        if previous.isEmpty {
            proxy.deleteBackward()
        } else {
            composer.deleteLastKey()
            replace(previous, with: composer.text, in: proxy)
        }
    }

    /// iOS 기본 자판처럼 두 단어씩 지웁니다.
    private func deleteWords() {
        endSyllable()
        let count = WordDeletion.count(before: textDocumentProxy.documentContextBeforeInput ?? "")
        for _ in 0..<count { textDocumentProxy.deleteBackward() }
    }

    // Marked text hides cursor moves from the keyboard, so the syllable is rewritten instead.
    private func replace(_ previous: String, with text: String, in proxy: UITextDocumentProxy) {
        if text.hasPrefix(previous) {
            proxy.insertText(String(text.dropFirst(previous.count)))
        } else {
            proxy.deleteBackward()
            if !text.isEmpty { proxy.insertText(text) }
        }
        lastEdit = Date()
        hostReportsText = proxy.documentContextBeforeInput != nil
        textAfterCursor = proxy.documentContextAfterInput ?? ""
    }

    /// 입력란이나 커서가 바뀌었거나 글자를 선택했으면 조합하던 글자를 더 고치지 않습니다.
    private func checkComposition() {
        guard !composer.text.isEmpty else { return }
        let proxy = textDocumentProxy
        // 커서가 맨 앞이면 앞 글자가 nil입니다. 앞 글자를 아예 알려 주지 않는 앱과는 구분합니다.
        // 같은 글자가 이어진 곳에서는 앞 글자만으로 알 수 없어, 조합 중에 바뀌지 않는 뒤 글자도 비교합니다.
        let moved = proxy.documentContextBeforeInput.map { !$0.hasSuffix(composer.text) } ?? hostReportsText
        let passed = (proxy.documentContextAfterInput ?? "") != textAfterCursor
        if moved || passed || composingDocument != proxy.documentIdentifier || proxy.selectedText?.isEmpty == false {
            endSyllable()
        }
    }

    private func finishComposition() { edit(.endSyllable) }

    private func endSyllable() {
        composer = HangulComposer()
        composingDocument = nil
    }

    private func insert(_ value: String) {
        cursorMover.stop()
        edit(.insert(value))
    }
}

extension KeyboardViewController {
    // 정중 변환이 글을 읽느라 옮긴 커서가 제자리로 돌아오기 전에는 시작하지 않습니다.
    private func startMovingCursor(at point: CGPoint) -> Bool {
        guard draftRead == nil, !cursorReturn.isActive, currentDocument != nil else { return false }
        if conversion.phase != .idle { returnToMain() }
        finishComposition()
        // 입력창의 폭과 글꼴은 알 수 없어 화면 폭에서 흔한 좌우 여백을 뺀 값과 설정에서 정한 본문 크기로 줄을 어림합니다.
        let width = view.bounds.inset(by: view.safeAreaInsets).width - 40
        let size = UIFont.preferredFont(forTextStyle: .body).pointSize
        return cursorMover.start(at: point, lineWidth: width, fontSize: size)
    }
}

/// 시스템 키보드 클릭음을 낼 수 있는 입력 화면입니다.
private final class ClickingInputView: UIInputView, UIInputViewAudioFeedback {
    var enableInputClicksWhenVisible: Bool { true }
}

/// 별점 창을 화면 전체에 덮습니다. 창이 열려 있어도 자판의 지구본으로는 키보드를 바꿀 수 있습니다.
private final class RatingPickerOverlay: UIView {
    private let globe: UIView

    init(picker: UIView, globe: UIView) {
        self.globe = globe
        super.init(frame: .zero)
        picker.frame = bounds
        picker.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        addSubview(picker)
        accessibilityViewIsModal = true
        accessibilityElements = globe.isHidden ? [picker] : [picker, globe]
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool {
        globe.isHidden || !globe.bounds.contains(convert(point, to: globe))
    }
}

extension KeyboardViewController {
    private func startConversion() {
        guard conversion.phase != .loading, draftRead == nil else { return }
        // 빈 입력은 문서 ID나 변환 권한을 확인하기 전에 안내합니다.
        // 글이 빈 줄로 시작하면 맨 앞에서도 hasText가 false이므로, 이때는 글을 읽어 본 뒤에 권한을 확인합니다.
        if !textDocumentProxy.hasText {
            if currentDocument == nil || textDocumentProxy.isSecureTextEntry == true {
                returnToMain()
                showNotice(ConversionDraft.emptyNotice)
                return
            }
        } else if !canConvert() {
            return
        }
        readConversionDraft()
    }

    private func refreshConversion() {
        guard case .result = conversion.phase, draftRead == nil,
              let draft = conversion.draft, currentDocument == draft.document,
              canConvert() else { return }
        clearNotice()
        beginConversion(draft)
    }

    private func canConvert() -> Bool {
        if let reason = unavailableReason {
            showNotice(reason)
            return false
        }
        return checkRepliesLeft()
    }

    private func insertConversion() {
        guard case .result(let result) = conversion.phase else { return }
        readConversionDraft(replacingWith: result)
    }

    // iOS가 커서 바로 앞 문장만 반환할 수 있어 변환 요청과 적용 시점에만 앞부분을 확인합니다.
    private func readConversionDraft(replacingWith result: String? = nil) {
        // 앞선 읽기가 옮긴 커서가 돌아오기 전에는 시작하지 않습니다.
        guard draftRead == nil, !cursorReturn.isActive, let document = currentDocument,
              textDocumentProxy.isSecureTextEntry != true else { return }
        // 스페이스로 옮긴 커서가 아직 반영되지 않았으면, 글을 읽느라 옮기는 커서와 섞이지 않게 기다립니다.
        cursorMover.stop { [weak self] in self?.startDraftRead(in: document, replacingWith: result) }
    }

    private func startDraftRead(in document: UUID, replacingWith result: String?) {
        keys.stopMovingCursor()
        finishComposition()
        clearNotice()
        let proxy = textDocumentProxy
        let tail = proxy.documentContextBeforeInput ?? ""
        let input = ConversionDraft(
            document: document, before: tail, after: proxy.documentContextAfterInput ?? "",
            hasSelection: !(proxy.selectedText ?? "").isEmpty
        )
        if input.hasSelection {
            returnToMain()
            showNotice(input.warning ?? ConversionDraft.emptyNotice)
            return
        }
        draftRead = DraftRead(document: document, result: result, start: (tail, input.after))
        restartReadTimer()
        continueDraftRead()
    }

    private func restartReadTimer() {
        readTimer?.invalidate()
        readTimer = Timer.scheduledTimer(withTimeInterval: DraftCursor.timeLimit, repeats: false) { [weak self] _ in
            guard let self else { return }
            returnToMain()
            // 빈 입력창에서 앱이 이동을 알리지 않은 경우입니다.
            showNotice(textDocumentProxy.hasText ? "답글을 확인하지 못했어요. 다시 시도해 주세요" : ConversionDraft.emptyNotice)
        }
    }

    // adjustTextPosition 직후에는 임시로 빈 문자열이 보이므로 다음 textDidChange에서 이어갑니다.
    // 앱이 알린 뒤에도 앞뒤 글이 그대로이거나 비어 있으면 잠시 뒤 settled로 다시 확인합니다. Safari는 옮기기 전에도 한 번 알립니다.
    private func continueDraftRead(settled: Bool = false) {
        settleTimer?.invalidate()
        guard var read = draftRead else { return }
        let proxy = textDocumentProxy
        guard currentDocument == read.document, proxy.isSecureTextEntry != true,
              (proxy.selectedText ?? "").isEmpty else {
            clearDraftRead()
            returnToMain()
            return
        }
        let part = proxy.documentContextBeforeInput ?? ""
        let after = proxy.documentContextAfterInput ?? ""
        let progress = read.cursor.progress(before: part, after: after, settled: settled)
        switch progress {
        case .waiting:
            guard !settled else { return }
            settleTimer = Timer.scheduledTimer(withTimeInterval: 0.05, repeats: false) { [weak self] _ in
                self?.continueDraftRead(settled: true)
            }
            return
        case .changed:
            clearDraftRead()
            returnToMain()
            showNotice("답글이 바뀌었어요. 다시 변환해 주세요")
            return
        case .arrived, .ignored: break
        }
        let step: Int
        // 중간에서 수정한 경우 먼저 끝까지 이동한 뒤 이전 문장들을 읽습니다.
        if let next = read.cursor.requestTowardEnd(before: part, after: after, isIgnored: progress == .ignored) {
            draftRead = read
            moveForDraftRead(next)
            return
        } else if let offset = read.returnOffset {
            checkDraftRead(read, at: offset, before: part, after: after)
            return
        } else if part.isEmpty {
            guard !read.parts.isEmpty else {
                clearDraftRead()
                returnToMain()
                showNotice(ConversionDraft.emptyNotice)
                return
            }
            // 결과를 넣을 때는 끝에서부터 지우므로 끝으로, 변환할 글을 읽을 때는 원래 자리로 갑니다.
            step = read.result == nil
                ? -read.cursor.requestedOffset : read.parts.reduce(0) { $0 + $1.utf16.count }
            read.returnOffset = step
            if step == 0 {
                checkDraftRead(read, at: 0, before: part, after: after)
                return
            }
        } else {
            read.parts.append(part)
            step = -part.utf16.count
        }
        var destination: (before: String, after: String)?
        if read.returnOffset != nil {
            destination = read.result == nil ? read.start : (read.parts.first ?? "", "")
        }
        read.cursor.request(step, before: part, after: after, destination: destination)
        draftRead = read
        moveForDraftRead(step)
    }

    /// 돌아온 자리의 앞뒤 글이 읽은 글과 맞을 때만 변환하거나 결과를 넣습니다.
    private func checkDraftRead(_ read: DraftRead, at offset: Int, before: String, after: String) {
        clearDraftRead()
        let original = read.parts.reversed().joined()
        // 삽입 직후와 커서 복귀 시 iOS가 제공하는 문맥의 길이는 다를 수 있습니다.
        guard let head = String(original.utf16.prefix(offset)), let tail = String(original.utf16.dropFirst(offset)),
              before.isEmpty == head.isEmpty, head.hasSuffix(before), tail.hasPrefix(after) else {
            returnToMain()
            showNotice("답글이 바뀌었어요. 다시 변환해 주세요")
            return
        }
        let draft = ConversionDraft(document: read.document, before: original, after: "", hasSelection: false)
        finishDraftRead(draft, replacingWith: read.result)
    }

    private func moveForDraftRead(_ step: Int) {
        restartReadTimer()
        textDocumentProxy.adjustTextPosition(byCharacterOffset: step)
    }

    private func clearDraftRead() {
        readTimer?.invalidate()
        readTimer = nil
        settleTimer?.invalidate()
        settleTimer = nil
        draftRead = nil
    }

    private func cancelDraftRead() {
        guard let read = draftRead else { return }
        clearDraftRead()
        cursorReturn.begin(in: read.document, from: read.cursor, to: read.start)
    }

    private func finishDraftRead(_ draft: ConversionDraft, replacingWith result: String?) {
        if let result {
            let matches = conversion.draft == draft && conversion.phase == .result(result)
            returnToMain()
            guard matches, currentDocument == draft.document else {
                showNotice("답글이 바뀌었어요. 다시 변환해 주세요")
                return
            }
            let proxy = textDocumentProxy
            for _ in draft.before { proxy.deleteBackward() }
            proxy.insertText(result)
        } else if canConvert() {
            beginConversion(draft)
        }
    }

    private func beginConversion(_ draft: ConversionDraft) {
        if let warning = conversion.begin(draft) {
            returnToMain()
            showNotice(warning)
        } else {
            conversionHeight = 54
            renderToolbar()
            startRequest(in: draft.document)
        }
    }
}

// MARK: - AI 요청

extension KeyboardViewController {
    private func stopObservingNetwork() {
        pathMonitor?.cancel()
        pathMonitor = nil
        // 새 모니터의 첫 응답 전에는 이전 세션의 오프라인 판정으로 요청을 막지 않습니다.
        online = true
    }

    private func observeNetwork() {
        stopObservingNetwork()
        guard hasFullAccess else { return }
        let monitor = NWPathMonitor()
        pathMonitor = monitor
        monitor.pathUpdateHandler = { [weak self, weak monitor] path in
            Task { @MainActor in
                guard let self, let monitor, self.visible, self.pathMonitor === monitor else { return }
                self.networkChanged(online: path.status == .satisfied)
            }
        }
        monitor.start(queue: .main)
    }

    private func networkChanged(online: Bool) {
        guard self.online != online else { return }
        self.online = online
        if !online, pendingRequest != nil, let document = activeDocument {
            cancelRequest()
            finishRequest(in: document, succeeded: false)
        } else if case .main = screen {
            renderToolbar()
        }
    }

    private func cancelRequest() {
        pendingRequest?.cancel()
        pendingRequest = nil
    }

    // 화면을 다시 그리더라도 요청 제한 시간은 처음 요청한 시점부터 계산합니다.
    private func startRequest(in document: UUID) {
        cancelRequest()
        guard unavailableReason == nil else {
            finishRequest(in: document, succeeded: false)
            return
        }
        pendingRequest = Task { [weak self, ai] in
            let succeeded: Bool
            do {
                try await ai.perform()
                succeeded = true
            } catch {
                succeeded = false
            }
            guard !Task.isCancelled else { return }
            self?.finishRequest(in: document, succeeded: succeeded)
        }
    }

    private func finishRequest(in document: UUID, succeeded: Bool) {
        pendingRequest = nil
        guard visible, currentDocument == document, textDocumentProxy.isSecureTextEntry != true else {
            checkDocument()
            return
        }
        let ready = succeeded && unavailableReason == nil
        if conversion.phase == .loading, conversion.draft?.document == document {
            guard ready, let result = conversion.mockResult() else {
                returnToMain()
                showNotice(PoliteConversion.failureNotice)
                return
            }
            conversion.finish(result)
            renderToolbar()
        } else if case .generation(var flow) = screen, flow.document == document,
                  case .preparing(let tone) = flow.phase {
            guard ready else {
                openPhrases()
                showNotice(ReplyGeneration.fallbackNotice)
                return
            }
            flow.finish(tone)
            show(.generation(flow))
        }
    }
}
