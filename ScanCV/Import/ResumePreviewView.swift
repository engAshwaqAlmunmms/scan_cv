import SwiftUI

/// Shows an added file and its details before it is analyzed.
struct ResumePreviewView: View {
    let resume: ResumeRecord

    var body: some View {
        VStack(spacing: 0) {
            FileSummary(resume: resume).padding(16)
            DocumentPreview(url: resume.fileURL)
        }
        .background(Theme.background)
        .navigationTitle(tr("Your CV"))
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct FileSummary: View {
    let resume: ResumeRecord

    var body: some View {
        HStack(spacing: 14) {
            Text(resume.kind?.displayName ?? "")
                .font(.caption.weight(.bold))
                .foregroundStyle(Theme.accent)
                .frame(width: 48, height: 56)
                .background(Theme.accent.opacity(0.12), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            VStack(alignment: .leading, spacing: 3) {
                Text(resume.fileName).font(.headline).lineLimit(2).truncationMode(.middle)
                Text(resume.sizeText).font(.subheadline).foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }
}
