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

    func replies(for tone: ReplyTone) -> [String] {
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

    let document: UUID
    let example: ReviewExample
    private(set) var tone: ReplyTone
    private(set) var phase: Phase

    init(_ example: ReviewExample, tone: ReplyTone, document: UUID) {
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
        phase = .results(example.replies(for: tone))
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
