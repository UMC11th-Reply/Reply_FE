import Foundation

enum ReplyTone: String, CaseIterable {
    case polite = "정중하게"
    case friendly = "친근하게"
    case brief = "짧게"

    var progress: String {
        switch self {
        case .polite: return "정중한 답글 준비 중..."
        case .friendly: return "친근한 답글 준비 중..."
        case .brief: return "짧은 답글 준비 중..."
        }
    }
}

/// C102 연동 전까지 별점과 예시 키워드로 목데이터를 선택합니다.
enum ReviewExample {
    case complaint, praise

    init(review: String, rating: Int?) {
        if let rating {
            self = rating <= 3 ? .complaint : .praise
        } else {
            let keywords = ["불만", "불쾌", "환불", "머리카락", "불편", "실망", "맛없"]
            self = keywords.contains(where: { review.contains($0) }) ? .complaint : .praise
        }
    }

    var situation: String { self == .complaint ? "심각한 불만" : "칭찬" }
    var reason: String { self == .complaint ? "위생" : "맛" }
    var count: Int { self == .complaint ? 3 : 1 }

    func replies(for tone: ReplyTone, including notices: [ReplyNotice]) -> [String] {
        guard !notices.isEmpty else { return replies(for: tone) }
        let body: [String]
        if self == .praise {
            let groupOrder = notices.contains(.groupOrder)
            switch tone {
            case .polite:
                body = [groupOrder ? "맛있게 드셔 주셔서 감사합니다. 단체 주문도 가능합니다." : "맛있게 드셔 주셔서 감사합니다."]
            case .friendly:
                body = [groupOrder ? "맛있게 드셔 주셔서 감사해요! 단체 주문도 가능해요." : "맛있게 드셔 주셔서 감사해요!"]
            case .brief:
                body = [groupOrder ? "감사합니다! 단체 주문도 가능합니다." : "감사합니다!"]
            }
        } else {
            body = replies(for: tone)
        }
        let suffix = notices.map(\.text).joined(separator: " ")
        return body.map { $0 + " " + suffix }
    }

    private func replies(for tone: ReplyTone) -> [String] {
        switch (self, tone) {
        case (.complaint, .polite):
            return [
                "고객님, 음식에서 머리카락이 나와 많이 불쾌하셨을 텐데 진심으로 사과드립니다. 가게로 연락 주시면 바로 조치해 드리겠습니다.",
                "불편한 경험을 드려 정말 죄송합니다. 위생모 착용과 조리 과정을 바로 다시 점검해 같은 일이 없도록 하겠습니다.",
                "기대하고 주문하셨을 텐데 실망을 드려 죄송합니다. 배달앱 고객센터로 환불을 요청해 주시면 확인 후 안내드리겠습니다.",
            ]
        case (.complaint, .friendly):
            return [
                "많이 놀라셨을 텐데 정말 죄송해요. 가게로 연락 주시면 주문 내역을 확인하고 바로 도와드릴게요.",
                "식사에 불편을 드려 죄송해요. 위생모 착용부터 포장까지 하나씩 다시 살펴볼게요.",
                "기대하셨을 텐데 실망을 드려 죄송해요. 배달앱에서 환불을 요청해 주시면 확인하고 안내드릴게요.",
            ]
        case (.complaint, .brief):
            return [
                "불편을 드려 죄송합니다. 가게로 연락 주시면 바로 확인하겠습니다.",
                "죄송합니다. 조리와 포장 위생을 다시 점검하겠습니다.",
                "죄송합니다. 배달앱을 통해 환불 절차를 안내드리겠습니다.",
            ]
        case (.praise, .polite):
            return ["두부까지 맛있게 드셔 주셔서 감사합니다. 샌드위치와 샐러드도 늘 신선하게 준비하겠습니다."]
        case (.praise, .friendly):
            return ["두부까지 맛있게 드셔 주셔서 감사해요! 샌드위치도 마음에 드셨다니 다행이에요. 또 들러 주세요."]
        case (.praise, .brief):
            return ["맛있게 드셔 주셔서 감사합니다. 또 들러 주세요!"]
        }
    }
}

struct ReplyGeneration {
    enum Phase: Equatable {
        case preparing(ReplyTone)
        case results([String])
    }

    let notices: [ReplyNotice]
    let document: UUID
    let example: ReviewExample
    private(set) var tone: ReplyTone
    private(set) var phase: Phase

    init(_ example: ReviewExample, tone: ReplyTone, document: UUID, notices: [ReplyNotice] = []) {
        self.notices = notices
        self.document = document
        self.example = example
        self.tone = tone
        phase = .preparing(tone)
    }

    mutating func generate(_ tone: ReplyTone) {
        self.tone = tone
        phase = .preparing(tone)
    }

    mutating func finish(_ tone: ReplyTone) {
        guard phase == .preparing(tone) else { return }
        phase = .results(example.replies(for: tone, including: notices))
    }

    var showsKeys: Bool {
        if case .results = phase { return example == .praise }
        return false
    }

    func contains(_ reply: String, in document: UUID) -> Bool {
        guard self.document == document, case .results(let replies) = phase else { return false }
        return replies.contains(reply)
    }
}

/// 가게 공지 연동 전에는 진행 상태와 관련 키워드를 목데이터로 제공합니다.
struct ReplyNotice: Equatable {
    enum Scope: Equatable {
        case everyReply
        case related([String])
    }

    let text: String
    let scope: Scope
    var isOngoing = true

    static let groupOrder = ReplyNotice(
        text: "단체 주문은 하루 전에 전화로 말씀해 주세요.", scope: .related(["단체주문", "대량주문"])
    )
    static let examples = [
        groupOrder,
        ReplyNotice(text: "이번 달에는 음료 주문 시 쿠키를 드려요.", scope: .related(["음료", "커피"])),
    ]

    static func matching(_ review: String, in notices: [ReplyNotice] = examples, enabled: Bool = true) -> [ReplyNotice] {
        guard enabled else { return [] }
        let active = notices.filter(\.isOngoing)
        let compact = review.filter { !$0.isWhitespace }
        let required = active.filter { $0.scope == .everyReply }
        let related = active.filter { notice in
            guard case .related(let keywords) = notice.scope else { return false }
            return keywords.contains { compact.contains($0) }
        }
        return Array((required + related).prefix(2))
    }
}
