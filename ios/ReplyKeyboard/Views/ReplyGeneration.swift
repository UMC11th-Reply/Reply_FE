import Foundation
import ReplyKeyboardUI

/// 별점과 예시 키워드로 최초 분류를 정합니다.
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

    var classification: ReviewClassification {
        self == .complaint ? .init(.serious, reason: .hygiene) : .init(.praise, reason: .taste)
    }

    func replyBodies(for tone: ReplyTone, notices: [ReplyNotice]) -> [String] {
        guard !notices.isEmpty else { return replies(for: tone) }
        let body: [String]
        if self == .praise {
            let groupOrder = notices.contains(.groupOrder)
            switch tone {
            case .friendly:
                body = [groupOrder ? "맛있게 드셔 주셔서 감사해요! 단체 주문도 가능해요." : "맛있게 드셔 주셔서 감사해요!"]
            case .polite:
                body = [groupOrder ? "맛있게 드셔 주셔서 감사합니다. 단체 주문도 가능합니다." : "맛있게 드셔 주셔서 감사합니다."]
            case .simple:
                body = [groupOrder ? "감사합니다! 단체 주문도 가능합니다." : "감사합니다!"]
            case .cheerful:
                body = [groupOrder ? "맛있게 드셨다니 신나요 😊 단체 주문도 환영해요!" : "맛있게 드셨다니 신나요 😊"]
            case .personal:
                body = [groupOrder ? "맛있게 드셔 주셔서 감사해요 :) 단체 주문도 가능해요." : "맛있게 드셔 주셔서 감사해요 :)"]
            }
        } else {
            body = replies(for: tone)
        }
        return body
    }

    /// 불만 답글은 개선 약속, 상황 설명, 연락 안내 순서이고 환불이나 보상을 약속하지 않습니다.
    private func replies(for tone: ReplyTone) -> [String] {
        switch (self, tone) {
        case (.complaint, .friendly):
            return [
                "식사에 불편을 드려 정말 죄송해요. 위생모 착용부터 포장까지 하나씩 다시 살펴서 같은 일이 없도록 할게요.",
                "음식에서 머리카락이 나와 많이 놀라셨을 텐데 죄송해요. 조리할 때 위생모를 쓰고 있었는데 마지막 확인이 부족했어요. 앞으로 더 꼼꼼히 살필게요.",
                "불편을 드려 죄송해요. 가게로 연락 주시면 자세히 듣고 도와드릴게요.",
            ]
        case (.complaint, .polite):
            return [
                "불편한 경험을 드려 정말 죄송합니다. 위생모 착용과 조리 과정을 바로 다시 점검해 같은 일이 없도록 하겠습니다.",
                "음식에서 머리카락이 나와 많이 불쾌하셨을 텐데 죄송합니다. 조리할 때 위생모를 쓰고 있었지만 마지막 확인이 부족했습니다. 앞으로 더 꼼꼼히 살피겠습니다.",
                "불편 드려 죄송합니다. 가게로 연락 주시면 자세히 듣고 도와드리겠습니다.",
            ]
        case (.complaint, .simple):
            return [
                "죄송합니다. 조리와 포장 위생을 다시 점검하겠습니다.",
                "죄송합니다. 위생모를 쓰고 조리했지만 마지막 확인이 부족했습니다.",
                "불편을 드려 죄송합니다. 가게로 연락 주시면 바로 확인하겠습니다.",
            ]
        case (.complaint, .cheerful):
            return [
                "즐거운 식사 시간에 불편을 드려 정말 죄송해요! 위생모부터 조리 과정까지 싹 다시 점검해서 다음에는 기분 좋은 한 끼로 준비할게요.",
                "머리카락 때문에 많이 속상하셨죠? 정말 죄송해요! 위생모를 쓰고 조리했는데 마지막 확인이 부족했어요. 앞으로는 두 번, 세 번 살필게요.",
                "불편을 드려 정말 죄송해요! 가게로 연락 주시면 귀 기울여 듣고 도와드릴게요.",
            ]
        case (.complaint, .personal):
            return [
                "불편을 드려 죄송해요. 위생모 착용이랑 조리 과정을 다시 점검해서 같은 일 없게 할게요.",
                "머리카락이 나와서 많이 불쾌하셨죠, 죄송해요. 위생모는 쓰고 있었는데 마지막 확인이 부족했어요. 더 꼼꼼히 볼게요.",
                "죄송해요. 가게로 연락 주시면 자세히 듣고 도와드릴게요.",
            ]
        case (.praise, .friendly):
            return ["두부까지 맛있게 드셔 주셔서 감사해요! 샌드위치도 마음에 드셨다니 다행이에요. 또 들러 주세요."]
        case (.praise, .polite):
            return ["두부까지 맛있게 드셔 주셔서 감사합니다. 샌드위치와 샐러드도 늘 신선하게 준비하겠습니다."]
        case (.praise, .simple):
            return ["맛있게 드셔 주셔서 감사합니다. 또 들러 주세요!"]
        case (.praise, .cheerful):
            return ["두부의 매력을 알아봐 주셨군요 😊 샌드위치랑 샐러드도 신선하게 준비해 둘게요. 또 놀러 오세요!"]
        case (.praise, .personal):
            return ["두부까지 맛있게 드셔 주셔서 감사해요 :) 샌드위치도 늘 같은 맛으로 준비할게요. 또 들러 주세요!"]
        }
    }
}

struct ReplyGeneration {
    static let fallbackNotice = "지금은 기본 문구를 보여 드려요"

    enum Phase: Equatable {
        case preparing(ReplyTone)
        case results([String])
    }

    let notices: [ReplyNotice]
    let document: UUID
    private let example: ReviewExample
    var original: ReviewClassification { example.classification }
    private(set) var classification: ReviewClassification
    private(set) var editing: ReviewClassification?
    // 초기화는 최초 판단으로, 재생성은 지금 표시 중인 답글의 분류를 기준으로 합니다.
    var canApply: Bool { editing.map { $0 != classification } ?? false }
    var candidateCount: Int { classification.situation.isNegative ? 3 : 1 }
    private(set) var tone: ReplyTone
    private(set) var phase: Phase

    init(_ example: ReviewExample, tone: ReplyTone, document: UUID, notices: [ReplyNotice] = []) {
        self.notices = notices
        self.document = document
        self.example = example
        classification = example.classification
        self.tone = tone
        phase = .preparing(tone)
    }

    enum Edit {
        case open, change(ReviewClassification), cancel, apply
    }

    mutating func edit(_ action: Edit) {
        guard case .results = phase else { return }
        switch action {
        case .open: editing = classification
        case .change(let value):
            if editing != nil { editing = value }
        case .cancel: editing = nil
        case .apply:
            guard let editing, canApply else { return }
            classification = editing
            self.editing = nil
            generate(tone)
        }
    }

    mutating func generate(_ tone: ReplyTone) {
        self.tone = tone
        phase = .preparing(tone)
    }

    mutating func finish(_ tone: ReplyTone) {
        guard phase == .preparing(tone) else { return }
        let body = classification == original ? example.replyBodies(for: tone, notices: notices) : revisedReplies()
        let suffix = notices.map { " " + $0.text }.joined()
        phase = .results(body.map { $0 + suffix })
    }

    var showsKeys: Bool {
        if case .results = phase { return editing == nil && candidateCount == 1 }
        return false
    }

    func contains(_ reply: String, in document: UUID) -> Bool {
        guard editing == nil, self.document == document, case .results(let replies) = phase else { return false }
        return replies.contains(reply)
    }
}

private extension ReplyGeneration {
    func revisedReplies() -> [String] {
        let reasons = classification.orderedReasons.map { $0.rawValue }.joined(separator: "·")
        let topic = reasons.isEmpty ? "말씀해 주신 내용" : reasons + " 관련 의견"
        switch classification.situation {
        case .praise: return [praiseReply(topic)]
        case .request: return [requestReply(topic)]
        case .partial: return complaintReplies(topic, opening: "아쉬운 부분을 알려주셔서 \(formal ? "감사합니다" : "감사해요").")
        case .serious: return complaintReplies(topic, opening: "큰 불편을 드려 진심으로 \(formal ? "죄송합니다" : "죄송해요").")
        case .abusive: return complaintReplies(topic, opening: "정확한 안내를 위해 주문 내역 확인이 \(formal ? "필요합니다" : "필요해요").")
        }
    }

    var formal: Bool { tone == .polite || tone == .simple }

    func praiseReply(_ topic: String) -> String {
        switch tone {
        case .friendly: return "소중한 리뷰 감사해요! \(topic) 덕분에 힘이 나요. 다음에도 정성껏 준비할게요."
        case .polite: return "소중한 리뷰 감사합니다. \(topic) 덕분에 힘이 납니다. 다음에도 정성껏 준비하겠습니다."
        case .simple: return "칭찬 감사합니다! 또 찾아주세요."
        case .cheerful: return "기분 좋은 리뷰 감사해요 😊 \(topic) 덕분에 오늘도 힘이 솟아요. 또 놀러 오세요!"
        case .personal: return "리뷰 남겨 주셔서 감사해요 :) \(topic) 덕분에 힘이 나요. 또 들러 주세요!"
        }
    }

    func requestReply(_ topic: String) -> String {
        switch tone {
        case .friendly: return "소중한 리뷰 감사해요! \(topic)을 참고해 요청하신 사항을 꼼꼼히 확인할게요."
        case .polite: return "소중한 리뷰 감사합니다. \(topic)을 참고해 요청하신 사항을 꼼꼼히 확인하겠습니다."
        case .simple: return "요청하신 내용을 확인하겠습니다."
        case .cheerful: return "좋은 의견 감사해요 😊 \(topic)을 참고해 요청하신 사항을 얼른 살펴볼게요!"
        case .personal: return "리뷰 남겨 주셔서 감사해요 :) \(topic)을 참고해서 요청하신 사항을 확인해 볼게요."
        }
    }

    /// 최초 답글과 같이 개선 약속, 상황 설명, 연락 안내 순서입니다.
    func complaintReplies(_ topic: String, opening: String) -> [String] {
        switch tone {
        case .friendly:
            return [
                "\(opening) \(topic)을 꼼꼼히 살펴서 부족한 부분을 고칠게요.",
                "\(topic)은 주문부터 전달까지 하나씩 확인하고 있어요. 놓친 부분이 없는지 잘 살펴볼게요.",
                "\(opening) 가게로 연락 주시면 자세히 듣고 도와드릴게요.",
            ]
        case .polite:
            return [
                "\(opening) \(topic)을 담당자와 공유하고 부족한 부분을 개선하겠습니다.",
                "\(topic)은 주문부터 전달까지의 과정을 하나씩 확인하고 있습니다. 놓친 부분이 없는지 꼼꼼히 살피겠습니다.",
                "\(opening) 가게로 연락 주시면 자세히 듣고 도와드리겠습니다.",
            ]
        case .simple:
            return [
                "\(topic)을 확인하고 개선하겠습니다.",
                "\(topic)은 준비 과정을 확인하고 있습니다.",
                "\(opening) 가게로 연락 주시면 확인하겠습니다.",
            ]
        case .cheerful:
            return [
                "\(opening) \(topic)을 싹 점검해서 더 나아진 모습을 보여 드릴게요!",
                "\(topic)은 주문부터 전달까지 하나하나 되짚어 보고 있어요. 놓친 부분이 없는지 두 번, 세 번 살필게요!",
                "\(opening) 가게로 연락 주시면 귀 기울여 듣고 도와드릴게요!",
            ]
        case .personal:
            return [
                "\(opening) \(topic)을 다시 점검해서 부족한 부분은 고칠게요.",
                "\(topic)은 준비 과정부터 다시 확인하고 있어요. 더 꼼꼼히 볼게요.",
                "\(opening) 가게로 연락 주시면 듣고 도와드릴게요.",
            ]
        }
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
