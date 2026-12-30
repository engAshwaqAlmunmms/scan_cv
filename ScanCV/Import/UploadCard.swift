import SwiftUI
import UniformTypeIdentifiers

/// The main action of the app: choose, drop or scan a CV.
struct UploadCard: View {
    /// Receives a readable file URL. The file is only guaranteed to exist during the call.
    let onFile: (URL) -> Void
    @State private var showsPicker = false
    @State private var showsCamera = false
    @State private var isTargeted = false
    @State private var problem: String?

    var body: some View {
        VStack(spacing: 16) {
            Image(systemName: "doc.viewfinder")
                .font(.system(size: 42, weight: .light))
                .foregroundStyle(Theme.accent)
                .accessibilityHidden(true)
            VStack(spacing: 4) {
                Text(tr("Add your CV")).font(.title3.weight(.semibold))
                Text(tr("PDF, DOCX or DOC, up to 25 MB")).font(.subheadline).foregroundStyle(.secondary)
            }
            Button { showsPicker = true } label: { Label(tr("Choose a file"), systemImage: "folder") }
                .buttonStyle(.primary)
            if DocumentCamera.isSupported {
                Button { showsCamera = true } label: {
                    Label(tr("Scan a paper CV"), systemImage: "camera").frame(minHeight: 44)
                }
            }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(20)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: Theme.radius, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: Theme.radius, style: .continuous)
                .strokeBorder(Theme.accent.opacity(isTargeted ? 1 : 0.35), style: StrokeStyle(lineWidth: isTargeted ? 3 : 1.5, dash: [7, 5]))
        }
        .onDrop(of: DocumentKind.contentTypes, isTargeted: $isTargeted, perform: drop)
        .fileImporter(isPresented: $showsPicker, allowedContentTypes: DocumentKind.contentTypes) { result in
            switch result {
            case .success(let url): onFile(url)
            case .failure(let error): problem = error.localizedDescription
            }
        }
        .fullScreenCover(isPresented: $showsCamera) {
            DocumentCamera { result in
                showsCamera = false
                switch result {
                case .success(let url): onFile(url)
                case .failure(let error): problem = error.localizedDescription
                case nil: break
                }
            }
            .ignoresSafeArea()
        }
        .alert(tr("The file wasn't added"), isPresented: Binding(get: { problem != nil }, set: { if !$0 { problem = nil } })) {
            Button(tr("OK")) {}
        } message: {
            Text(problem ?? "")
        }
    }

    private func drop(_ providers: [NSItemProvider]) -> Bool {
        guard let provider = providers.first,
              let type = DocumentKind.contentTypes.first(where: { provider.hasItemConformingToTypeIdentifier($0.identifier) }) else { return false }
        _ = provider.loadFileRepresentation(forTypeIdentifier: type.identifier) { url, error in
            // The system deletes its copy when this block returns, so keep our own first.
            let copy = url.flatMap { url -> URL? in
                let folder = URL.temporaryDirectory.appending(path: UUID().uuidString)
                let target = folder.appending(path: url.lastPathComponent)
                try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                return (try? FileManager.default.copyItem(at: url, to: target)) == nil ? nil : target
            }
            Task { @MainActor in
                if let copy {
                    onFile(copy)
                    try? FileManager.default.removeItem(at: copy.deletingLastPathComponent())
                } else {
                    problem = error?.localizedDescription ?? DocumentError.damaged.localizedDescription
                }
            }
        }
        return true
    }
}
