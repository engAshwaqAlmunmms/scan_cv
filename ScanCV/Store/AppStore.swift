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
    private(set) var resumes: [ResumeRecord] = []
    private var mappings: [ATSSystem: ATSMapping] = [:]
    /// Set when saving fails, and shown to the user.
    var saveError: String?

    @ObservationIgnored let container: ModelContainer
    @ObservationIgnored var context: ModelContext { container.mainContext }

    init(inMemory: Bool = false) throws {
        let schema = Schema([ProfileRecord.self, ProfileRevision.self, ResumeRecord.self, MappingRecord.self])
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
        reloadResumes()
        for record in (try? context.fetch(FetchDescriptor<MappingRecord>())) ?? [] {
            if let saved = try? JSONDecoder().decode(ATSMapping.self, from: record.payload) { mappings[saved.system] = saved }
        }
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

    // MARK: CVs

    private func reloadResumes() {
        resumes = (try? context.fetch(FetchDescriptor<ResumeRecord>(sortBy: [SortDescriptor(\.importedAt, order: .reverse)]))) ?? []
    }

    /// Checks a file and keeps a protected copy of it inside the app.
    func importResume(from source: URL) throws -> ResumeRecord {
        let hasAccess = source.startAccessingSecurityScopedResource()
        defer { if hasAccess { source.stopAccessingSecurityScopedResource() } }
        try DocumentReader.validate(source)

        let size = try source.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? 0
        let record = ResumeRecord(fileName: source.lastPathComponent, byteCount: size)
        let folder = try AppFolders.folder("Resumes/\(record.id.uuidString)", protection: .complete)
        do {
            try FileManager.default.copyItem(at: source, to: record.fileURL)
            try FileManager.default.setAttributes([.protectionKey: FileProtectionType.complete], ofItemAtPath: record.fileURL.path)
            context.insert(record)
            try context.save()
        } catch {
            context.rollback()
            try? FileManager.default.removeItem(at: folder)
            throw error
        }
        reloadResumes()
        return record
    }

    func finishAnalysis(of resume: ResumeRecord, with result: AnalysisResult) {
        resume.original = try? JSONEncoder().encode(result.profile)
        resume.draft = resume.original
        resume.analyzedAt = .now
        resume.status = .analyzed
        resume.failure = nil
        resume.engineCode = result.engine.rawValue
        resume.engineNote = result.status == .available ? nil : result.status.rawValue
        resume.usedOCR = result.usedOCR
        resume.fieldCount = result.profile.filledCount
        save()
    }

    func failAnalysis(of resume: ResumeRecord, with error: Error) {
        // A failed second attempt keeps the earlier results.
        if resume.draft == nil { resume.status = .failed }
        resume.failure = error.localizedDescription
        save()
    }

    func save() {
        do {
            try context.save()
            reloadResumes()
        } catch {
            report(error)
        }
    }

    func delete(_ resume: ResumeRecord) {
        let folder = resume.fileURL.deletingLastPathComponent()
        context.delete(resume)
        do {
            try context.save()
            try? FileManager.default.removeItem(at: folder)
            reloadResumes()
        } catch {
            report(error)
        }
    }

    /// Removes every file and record the app holds.
    func deleteEverything() {
        do {
            for record in try context.fetch(FetchDescriptor<ProfileRecord>()) { context.delete(record) }
            for record in try context.fetch(FetchDescriptor<ProfileRevision>()) { context.delete(record) }
            for record in try context.fetch(FetchDescriptor<ResumeRecord>()) { context.delete(record) }
            for record in try context.fetch(FetchDescriptor<MappingRecord>()) { context.delete(record) }
            try context.save()
            try? FileManager.default.removeItem(at: AppFolders.resumes)
            ExportFile.removeAll()
            profile = MasterProfile()
            profileUpdatedAt = nil
            mappings = [:]
            reloadRevisions()
            reloadResumes()
        } catch {
            report(error)
        }
    }

    // MARK: Job forms

    func mapping(for system: ATSSystem) -> ATSMapping { mappings[system] ?? .standard(for: system) }

    func saveMapping(_ mapping: ATSMapping) {
        do {
            let payload = try JSONEncoder().encode(mapping)
            let code = mapping.system.rawValue
            if let record = try context.fetch(FetchDescriptor<MappingRecord>(predicate: #Predicate { $0.systemCode == code })).first {
                record.payload = payload
            } else {
                context.insert(MappingRecord(systemCode: code, payload: payload))
            }
            try context.save()
            mappings[mapping.system] = mapping
        } catch {
            report(error)
        }
    }

    func report(_ error: Error) {
        context.rollback()
        saveError = tr("Your changes could not be saved. %@", error.localizedDescription)
    }
}

/// Folders for the user's data, encrypted by iOS while the device is locked.
enum AppFolders {
    static var resumes: URL { URL.applicationSupportDirectory.appending(path: "Resumes", directoryHint: .isDirectory) }

    static func database() throws -> URL { try folder("Database", protection: .completeUntilFirstUserAuthentication) }

    static func folder(_ name: String, protection: FileProtectionType) throws -> URL {
        let url = URL.applicationSupportDirectory.appending(path: name, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true, attributes: [.protectionKey: protection])
        return url
    }
}
