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

/// An uploaded CV and what was read from it.
@Model
final class ResumeRecord {
    enum Status: String {
        case imported, analyzed, failed
    }

    @Attribute(.unique) var id: UUID
    var fileName: String
    var byteCount: Int
    var importedAt: Date
    var analyzedAt: Date?
    var statusCode: String
    var failure: String?
    var engineCode: String?
    /// Why the smart analysis wasn't used.
    var engineNote: String?
    var usedOCR = false
    var fieldCount = 0
    /// The analysis exactly as it was produced, kept so edits never hide the original reading.
    var original: Data?
    /// The analysis with the user's edits.
    var draft: Data?

    init(id: UUID = UUID(), fileName: String, byteCount: Int) {
        self.id = id
        self.fileName = fileName
        self.byteCount = byteCount
        importedAt = .now
        statusCode = Status.imported.rawValue
    }

    var status: Status {
        get { Status(rawValue: statusCode) ?? .imported }
        set { statusCode = newValue.rawValue }
    }

    var kind: DocumentKind? { DocumentKind(rawValue: (fileName as NSString).pathExtension.lowercased()) }
    var fileURL: URL { AppFolders.resumes.appending(path: id.uuidString).appending(path: fileName) }

    var engine: AnalysisEngine { engineCode.flatMap(AnalysisEngine.init) ?? .standard }
    var smartStatus: SmartAnalysisStatus { engineNote.flatMap(SmartAnalysisStatus.init) ?? .available }

    var sizeText: String {
        byteCount.formatted(.byteCount(style: .file).locale(AppLanguage.current.locale))
    }

    var draftProfile: MasterProfile? {
        get { draft.flatMap { try? JSONDecoder().decode(MasterProfile.self, from: $0) } }
        set { draft = newValue.flatMap { try? JSONEncoder().encode($0) } }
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

/// The user's edited version of a job form.
@Model
final class MappingRecord {
    @Attribute(.unique) var systemCode: String
    var payload: Data

    init(systemCode: String, payload: Data) {
        self.systemCode = systemCode
        self.payload = payload
    }
}
