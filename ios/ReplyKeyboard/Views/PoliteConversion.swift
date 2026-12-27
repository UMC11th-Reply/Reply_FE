import Foundation

/// 변환 요청과 결과를 적용하는 시점에만 비교합니다. 입력 내용은 저장하지 않습니다.
struct ConversionDraft: Equatable {
    static let emptyNotice = "답글을 먼저 입력한 뒤 변환해주세요"

    let document: UUID
    let before: String
    let after: String
    let hasSelection: Bool

    var warning: String? {
        if !hasSelection,
           before.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
           after.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return Self.emptyNotice
        }
        if hasSelection || !after.isEmpty {
            return "커서를 답글 끝에 놓아 주세요"
        }
        return nil
    }
}

struct PoliteConversion {
    enum Phase: Equatable {
        case idle
        case loading
        case result(String)
    }

    static func unavailableReason(hasAccess: Bool, online: Bool = true, signedIn: Bool = true) -> String? {
        if !hasAccess { return "전체 접근 필요" }
        if !online { return "인터넷 연결 필요" }
        if !signedIn { return "로그인 필요" }
        return nil
    }

    private(set) var phase: Phase = .idle
    private(set) var draft: ConversionDraft?
    private(set) var previousResult: String?

    var longResult: String? {
        guard case .result(let text) = phase, text.count > 50 else { return nil }
        return text
    }

    mutating func begin(_ input: ConversionDraft) -> String? {
        guard phase != .loading else { return nil }
        if let warning = input.warning {
            reset()
            return warning
        }
        if case .result(let text) = phase, draft == input {
            previousResult = text
        } else {
            previousResult = nil
        }
        draft = input
        phase = .loading
        return nil
    }

    mutating func finish(_ text: String) {
        guard phase == .loading else { return }
        phase = .result(text)
    }

    mutating func reset() { self = PoliteConversion() }

    // 목 응답만 교체합니다. 표시 방식은 실제 결과의 글자 수와 카드 높이로 결정합니다.
    static let examples = [
        "두부까지 맛있게 드셔 주셔서 감사해요. 재택근무 하시는 날 또 찾아주세요!",
        "두부까지 맛있게 드셔 주셨다니 정말 기뻐요! 바쁜 재택근무 중에 저희 음식으로 든든한 한 끼 드셨길 바라요. 맛있게 드셨다는 말씀에 힘이 나네요 😊 다음에도 정성껏 준비해 드릴게요. 소중한 후기 감사합니다!",
        "두부까지 맛있게 드셔 주셨다니 정말 기뻐요! 바쁜 재택근무 중에 저희 음식으로 든든한 한 끼 드셨길 바라요. 샌드위치랑 샐러드도 처음 드셔 보셨는데 마음에 드셨다니 저희가 더 감사하네요. 두부는 매일 아침 가게에서 직접 만들어서, 그날 들어온 재료로만 준비하고 있어요. 맛있게 드셨다는 말씀에 저희도 힘이 나네요 😊 다음에 재택근무 하시는 날에도 생각나시면 또 찾아주세요. 그때도 정성껏 준비해 보내드릴게요. 소중한 후기 남겨주셔서 감사합니다!"
    ]

    func mockResult(delay: UInt64 = 1_200_000_000) async throws -> String {
        let candidates = Self.examples.filter { $0 != previousResult }
        return try await withThrowingTaskGroup(of: String.self) { group in
            group.addTask {
                try await Task.sleep(nanoseconds: delay)
                guard let result = candidates.randomElement() else { throw URLError(.badServerResponse) }
                return result
            }
            group.addTask {
                try await Task.sleep(nanoseconds: 10_000_000_000)
                throw URLError(.timedOut)
            }
            defer { group.cancelAll() }
            guard let result = try await group.next() else { throw CancellationError() }
            return result
        }
    }
}
