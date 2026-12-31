#if DEBUG
import Foundation

/// Development only: opens the app on a given screen with a CV already analyzed, for screenshots.
/// The CV goes through the same import, analysis and merge as any other file.
@MainActor
enum DemoLaunch {
    static let screen = ProcessInfo.processInfo.environment["DEMO_SCREEN"]
    private static var isPrepared = false

    static func prepare(_ store: AppStore) async {
        guard !isPrepared, let path = ProcessInfo.processInfo.environment["DEMO_CV"] else { return }
        isPrepared = true
        store.deleteEverything()
        do {
            let resume = try store.importResume(from: URL(filePath: path))
            let result = try await ResumeAnalyzer.analyze(resume.fileURL)
            store.finishAnalysis(of: resume, with: result)
            store.updateProfile(ProfileMerge.apply(ProfileMerge.changes(from: store.profile, to: result.profile), to: store.profile), reason: .merged)
        } catch {
            store.saveError = error.localizedDescription
        }
    }
}
#endif
