import Foundation
import Observation
import SwiftData

/// Owns everything the app saves. Views read `profile` and go through these methods to change it.
@MainActor
@Observable
final class AppStore {
    private(set) var profile = MasterProfile()
    private(set) var profileUpdatedAt: Date?
    private(set) var revisions: [ProfileRevision] = []
    /// Set when saving fails, and shown to the user.
    var saveError: String?

    @ObservationIgnored let container: ModelContainer
    @ObservationIgnored var context: ModelContext { container.mainContext }

    init(inMemory: Bool = false) throws {
        let schema = Schema([ProfileRecord.self, ProfileRevision.self])
        let configuration: ModelConfiguration
        if inMemory {
            configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        } else {
            configuration = ModelConfiguration(schema: schema, url: try AppFolders.database().appending(path: "ScanCV.store"))
        }
        container = try ModelContainer(for: schema, configurations: configuration)
        load()
    }

    private func load() {
        if let record = try? context.fetch(FetchDescriptor<ProfileRecord>()).first,
           let saved = try? JSONDecoder().decode(MasterProfile.self, from: record.payload) {
            profile = saved
            profileUpdatedAt = record.updatedAt
        }
        reloadRevisions()
    }

    private func reloadRevisions() {
        revisions = (try? context.fetch(FetchDescriptor<ProfileRevision>(sortBy: [SortDescriptor(\.date, order: .reverse)]))) ?? []
    }

    /// Replaces the profile and keeps the previous version in the change history.
    func updateProfile(_ newValue: MasterProfile, reason: ProfileRevision.Reason, detail: String = "") {
        guard newValue != profile else { return }
        do {
            if !profile.isEmpty {
                context.insert(ProfileRevision(date: .now, reason: reason, detail: detail, payload: try JSONEncoder().encode(profile)))
            }
            let payload = try JSONEncoder().encode(newValue)
            if let record = try context.fetch(FetchDescriptor<ProfileRecord>()).first {
                record.payload = payload
                record.updatedAt = .now
            } else {
                context.insert(ProfileRecord(payload: payload, updatedAt: .now))
            }
            try context.save()
            profile = newValue
            profileUpdatedAt = .now
            reloadRevisions()
        } catch {
            report(error)
        }
    }

    func restore(_ revision: ProfileRevision) {
        guard let old = revision.profile else { return }
        updateProfile(old, reason: .restored)
    }

    func report(_ error: Error) {
        context.rollback()
        saveError = tr("Your changes could not be saved. %@", error.localizedDescription)
    }
}

/// Folders for the user's data, encrypted by iOS while the device is locked.
enum AppFolders {
    static func database() throws -> URL { try folder("Database", protection: .completeUntilFirstUserAuthentication) }

    static func folder(_ name: String, protection: FileProtectionType) throws -> URL {
        let url = URL.applicationSupportDirectory.appending(path: name, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true, attributes: [.protectionKey: protection])
        return url
    }
}
