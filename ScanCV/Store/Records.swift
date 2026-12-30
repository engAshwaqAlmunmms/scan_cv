import Foundation
import SwiftData

/// The current master profile. There is only ever one row.
@Model
final class ProfileRecord {
    var payload: Data
    var updatedAt: Date

    init(payload: Data, updatedAt: Date) {
        self.payload = payload
        self.updatedAt = updatedAt
    }
}

/// A copy of the profile as it was before a change, so nothing is ever lost silently.
@Model
final class ProfileRevision {
    enum Reason: String {
        case edited, merged, restored
    }

    var date: Date
    var reasonCode: String
    var detail: String
    var payload: Data

    init(date: Date, reason: Reason, detail: String, payload: Data) {
        self.date = date
        self.reasonCode = reason.rawValue
        self.detail = detail
        self.payload = payload
    }

    var reason: Reason { Reason(rawValue: reasonCode) ?? .edited }
    var profile: MasterProfile? { try? JSONDecoder().decode(MasterProfile.self, from: payload) }

    var title: String {
        switch reason {
        case .edited: tr("Before a manual edit")
        case .merged: tr("Before adding %@", detail)
        case .restored: tr("Before restoring an older version")
        }
    }
}
