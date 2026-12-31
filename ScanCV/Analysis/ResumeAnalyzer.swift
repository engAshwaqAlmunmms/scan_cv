import Foundation

enum AnalysisEngine: String {
    case standard, smart, smartPartial

    var title: String {
        switch self {
        case .standard: tr("Standard analyzer")
        case .smart, .smartPartial: tr("Apple Intelligence")
        }
    }
}

struct AnalysisResult {
    var profile: MasterProfile
    var engine: AnalysisEngine
    /// Why the smart analysis wasn't used, when it wasn't.
    var status: SmartAnalysisStatus
    var usedOCR: Bool
}

enum AnalysisStep: Int, CaseIterable, Comparable {
    case reading, organizing, understanding

    static func < (lhs: Self, rhs: Self) -> Bool { lhs.rawValue < rhs.rawValue }

    var title: String {
        switch self {
        case .reading: tr("Reading the file")
        case .organizing: tr("Finding sections, dates and contacts")
        case .understanding: tr("Checking details with Apple Intelligence")
        }
    }
}

/// Runs the whole analysis on the device. Nothing in this path uses the network.
enum ResumeAnalyzer {
    static func analyze(_ url: URL, onStep: @escaping @Sendable (AnalysisStep, Double) -> Void = { _, _ in }) async throws -> AnalysisResult {
        onStep(.reading, 0)
        let document = try await DocumentReader.read(url) { onStep(.reading, $0) }
        try Task.checkCancellation()

        onStep(.organizing, 0)
        let isWrapped = DocumentKind(url: url) == .pdf
        var (profile, sections) = StructureAnalyzer.analyze(document, isWrapped: isWrapped)
        onStep(.organizing, 1)

        let status = SmartAnalysisStatus.current(for: document.text)
        var engine = AnalysisEngine.standard
        #if canImport(FoundationModels)
        if #available(iOS 26.0, *), status == .available {
            onStep(.understanding, 0)
            let analyzer = AppleIntelligenceAnalyzer(index: SourceIndex(document.text))
            let improved = try await analyzer.improve(profile, sections: sections) { onStep(.understanding, $0) }
            profile = improved.profile
            StructureAnalyzer.finish(&profile, text: document.text, usedOCR: false)
            engine = improved.isComplete ? .smart : .smartPartial
        }
        #endif
        try Task.checkCancellation()
        guard !profile.isEmpty else { throw DocumentError.empty }
        return AnalysisResult(profile: profile, engine: engine, status: status, usedOCR: document.usedOCR)
    }
}
