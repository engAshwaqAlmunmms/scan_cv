import SwiftUI

/// Shows an added file, analyzes it, then moves on to the results.
struct AnalysisView: View {
    let resume: ResumeRecord
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var phase = Phase.ready
    @State private var task: Task<Void, Never>?

    enum Phase: Equatable {
        case ready
        case working(AnalysisStep, Double)
        case failed(String)
    }

    var body: some View {
        VStack(spacing: 0) {
            FileSummary(resume: resume).padding(16)
            switch phase {
            case .working(let step, let progress):
                AnalysisProgress(step: step, progress: progress)
            case .ready, .failed:
                DocumentPreview(url: resume.fileURL)
            }
        }
        .background(Theme.background)
        .safeAreaInset(edge: .bottom) { actions }
        .navigationTitle(tr("Your CV"))
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            if let failure = resume.failure, resume.status == .failed { phase = .failed(failure) }
        }
        .onDisappear { task?.cancel() }
    }

    @ViewBuilder
    private var actions: some View {
        VStack(spacing: 12) {
            switch phase {
            case .ready:
                Button { start() } label: { Label(tr("Analyze my CV"), systemImage: "sparkle.magnifyingglass") }.buttonStyle(.primary)
                Text(tr("Everything happens on this device.")).font(.footnote).foregroundStyle(.secondary)
            case .working:
                Button(tr("Stop"), role: .cancel) {
                    task?.cancel()
                    phase = .ready
                }
                .frame(minHeight: 44)
            case .failed(let message):
                Label(message, systemImage: "exclamationmark.triangle")
                    .font(.subheadline).foregroundStyle(Theme.review)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Button(tr("Try again")) { start() }.buttonStyle(.primary)
            }
        }
        .padding(16)
        .background(.bar)
    }

    private func start() {
        phase = .working(.reading, 0)
        task = Task {
            do {
                let result = try await ResumeAnalyzer.analyze(resume.fileURL) { step, progress in
                    Task { @MainActor in
                        // Late updates must not bring back the progress screen.
                        if case .working(let current, _) = phase, step >= current { phase = .working(step, progress) }
                    }
                }
                let isRepeat = resume.draft != nil
                store.finishAnalysis(of: resume, with: result)
                if isRepeat { dismiss() }
            } catch is CancellationError {
                phase = .ready
            } catch {
                store.failAnalysis(of: resume, with: error)
                phase = .failed(error.localizedDescription)
            }
        }
    }
}

struct AnalysisProgress: View {
    let step: AnalysisStep
    let progress: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            Spacer()
            ForEach(AnalysisStep.allCases, id: \.self) { item in
                if item != .understanding || SmartAnalysisStatus.current() == .available {
                    HStack(spacing: 14) {
                        Group {
                            if item < step {
                                Image(systemName: "checkmark.circle.fill").foregroundStyle(Theme.accent)
                            } else if item == step {
                                ProgressView()
                            } else {
                                Image(systemName: "circle").foregroundStyle(.tertiary)
                            }
                        }
                        .frame(width: 28)
                        Text(item.title).font(.body.weight(item == step ? .semibold : .regular))
                            .foregroundStyle(item > step ? .secondary : .primary)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            ProgressView(value: progress).opacity(progress > 0 && progress < 1 ? 1 : 0)
            Spacer()
            Spacer()
        }
        .padding(.horizontal, 32)
        .frame(maxWidth: 480, maxHeight: .infinity)
        .frame(maxWidth: .infinity)
    }
}
