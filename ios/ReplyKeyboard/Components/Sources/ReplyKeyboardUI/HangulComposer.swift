public struct HangulComposer {
    private static let initials = Array("ㄱㄲㄴㄷㄸㄹㅁㅂㅃㅅㅆㅇㅈㅉㅊㅋㅌㅍㅎ")
    private static let vowels = Array("ㅏㅐㅑㅒㅓㅔㅕㅖㅗㅘㅙㅚㅛㅜㅝㅞㅟㅠㅡㅢㅣ")
    private static let finals = Array(" ㄱㄲㄳㄴㄵㄶㄷㄹㄺㄻㄼㄽㄾㄿㅀㅁㅂㅄㅅㅆㅇㅈㅊㅋㅌㅍㅎ")
    private static let joinedVowels: [String: Character] = [
        "ㅗㅏ": "ㅘ", "ㅗㅐ": "ㅙ", "ㅗㅣ": "ㅚ", "ㅜㅓ": "ㅝ",
        "ㅜㅔ": "ㅞ", "ㅜㅣ": "ㅟ", "ㅡㅣ": "ㅢ",
    ]
    private static let joinedFinals: [String: Character] = [
        "ㄱㅅ": "ㄳ", "ㄴㅈ": "ㄵ", "ㄴㅎ": "ㄶ", "ㄹㄱ": "ㄺ",
        "ㄹㅁ": "ㄻ", "ㄹㅂ": "ㄼ", "ㄹㅅ": "ㄽ", "ㄹㅌ": "ㄾ",
        "ㄹㅍ": "ㄿ", "ㄹㅎ": "ㅀ", "ㅂㅅ": "ㅄ",
    ]

    private var initial: Character?
    private var vowel: Character?
    private var final: Character?

    public init() {}

    /// 한글 자모인지 나타냅니다. 숫자나 기호는 조합할 수 없습니다.
    public static func accepts(_ key: Character) -> Bool {
        initials.contains(key) || vowels.contains(key)
    }

    public var text: String {
        guard let initial, let vowel,
              let i = Self.initials.firstIndex(of: initial),
              let v = Self.vowels.firstIndex(of: vowel),
              let f = Self.finals.firstIndex(of: final ?? " "),
              let scalar = UnicodeScalar(0xAC00 + ((i * 21 + v) * 28) + f) else {
            return (initial ?? vowel).map(String.init) ?? ""
        }
        return String(scalar)
    }

    // Returns any completed syllable, leaving only the current syllable in `text`.
    public mutating func append(_ key: Character) -> String {
        if Self.vowels.contains(key) {
            if let final {
                let pair = Self.joinedFinals.first { $0.value == final }?.key
                self.final = pair?.first
                let completed = text
                initial = pair?.last ?? final
                vowel = key
                self.final = nil
                return completed
            }
            if let vowel {
                if let joined = Self.joinedVowels[String([vowel, key])] {
                    self.vowel = joined
                    return ""
                }
                return start(vowel: key)
            }
            vowel = key
            return ""
        }

        if initial != nil, vowel != nil, Self.finals.contains(key) {
            if let final {
                if let joined = Self.joinedFinals[String([final, key])] {
                    self.final = joined
                    return ""
                }
            } else {
                final = key
                return ""
            }
        }
        return start(initial: key)
    }

    public mutating func deleteLastKey() {
        if let final {
            self.final = Self.joinedFinals.first { $0.value == final }?.key.first
        } else if let vowel {
            self.vowel = Self.joinedVowels.first { $0.value == vowel }?.key.first
        } else {
            initial = nil
        }
    }

    private mutating func start(initial: Character? = nil, vowel: Character? = nil) -> String {
        let completed = text
        self.initial = initial
        self.vowel = vowel
        final = nil
        return completed
    }
}
