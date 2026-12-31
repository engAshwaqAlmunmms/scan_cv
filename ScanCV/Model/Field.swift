import Foundation

/// One piece of profile data, with where it came from and how sure the app is about it.
struct Field: Codable, Hashable, Identifiable {
    enum Origin: String, Codable {
        /// Read from the CV text.
        case extracted
        /// Worked out from other values in the CV, such as years of experience from job dates.
        case calculated
        /// Written by the on-device model. Never treated as a fact until the user accepts it.
        case suggested
        /// Typed or edited by the user.
        case user
    }

    static let reviewThreshold = 0.75

    var id = UUID()
    var value = ""
    var confidence = 1.0
    /// The exact CV text the value was read from, used to highlight it in the original.
    var source: String?
    var origin = Origin.user
    var isConfirmed = false

    init() {}

    init(_ value: String, confidence: Double = 1, source: String? = nil, origin: Origin = .extracted) {
        self.value = value.trimmingCharacters(in: .whitespacesAndNewlines)
        self.confidence = min(max(confidence, 0), 1)
        self.source = source
        self.origin = origin
    }

    var isEmpty: Bool { value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    var needsReview: Bool {
        guard !isEmpty, !isConfirmed, origin != .user else { return false }
        return origin == .suggested || confidence < Self.reviewThreshold
    }

    mutating func edit(_ newValue: String) {
        guard newValue != value else { return }
        value = newValue
        origin = .user
        confidence = 1
    }

    mutating func confirm() { isConfirmed = true }

    // Two fields are equal when they say the same thing; the id only tracks rows on screen.
    static func == (lhs: Field, rhs: Field) -> Bool {
        lhs.value == rhs.value && lhs.confidence == rhs.confidence && lhs.source == rhs.source
            && lhs.origin == rhs.origin && lhs.isConfirmed == rhs.isConfirmed
    }

    func hash(into hasher: inout Hasher) {
        hasher.combine(value)
        hasher.combine(origin)
    }
}
