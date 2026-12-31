import PDFKit
import SwiftUI
import UIKit
import UniformTypeIdentifiers

struct ExportView: View {
    let profile: MasterProfile
    @State var format = ExportFormat.pdf
    @Environment(\.dismiss) private var dismiss
    @AppStorage("exportLanguage") private var languageCode = ""
    @State private var sections = Set(ProfileSection.allCases)
    @State private var share: ShareItem?
    @State private var saving: [URL] = []
    @State private var showsSaver = false
    @State private var showsPreview = false
    @State private var problem: String?
    @State private var message: String?

    struct ShareItem: Identifiable {
        let id = UUID()
        let urls: [URL]
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker(tr("Format"), selection: $format) {
                        ForEach(ExportFormat.allCases) { Text($0.title).tag($0) }
                    }
                    .pickerStyle(.segmented)
                } footer: { Text(format.detail) }

                if format == .pdf {
                    Section {
                        Picker(tr("Document language"), selection: language) {
                            ForEach(DocumentLanguage.allCases) { Text($0.title).tag($0) }
                        }
                    } footer: { Text(tr("Changes the headings and page direction. Your own text stays as you wrote it.")) }
                }
                if format != .json {
                    Section {
                        ForEach(available) { section in
                            Toggle(isOn: isIncluded(section)) { Label(section.title(), systemImage: section.symbol) }
                        }
                    } header: { Text(tr("Sections")).textCase(nil) } footer: {
                        if format == .csv { Text(tr("Each section becomes its own file.")) }
                    }
                }
                Section {
                    if format == .pdf {
                        Button { showsPreview = true } label: { Label(tr("Preview"), systemImage: "eye") }
                    }
                    Button { run { saving = $0; showsSaver = true } } label: { Label(tr("Save to Files"), systemImage: "folder") }
                    Button {
                        UIPasteboard.general.string = TextExporter.text(profile, sections: format == .json ? ProfileSection.allCases : ProfileSection.allCases.filter(sections.contains))
                        message = tr("Copied")
                    } label: { Label(message ?? tr("Copy as text"), systemImage: message == nil ? "doc.on.doc" : "checkmark") }
                }
                .disabled(isEmpty)
            }
            .safeAreaInset(edge: .bottom) {
                Button { run { share = ShareItem(urls: $0) } } label: { Label(tr("Share"), systemImage: "square.and.arrow.up") }
                    .buttonStyle(.primary)
                    .disabled(isEmpty)
                    .padding(16)
                    .background(.bar)
            }
            .navigationTitle(tr("Export"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button(tr("Close")) { dismiss() } } }
            .navigationDestination(isPresented: $showsPreview) { PDFExportPreview(data: exporter.data()) }
            .sheet(item: $share) { ShareSheet(urls: $0.urls).presentationDetents([.medium, .large]) }
            .fileMover(isPresented: $showsSaver, files: saving) { result in
                switch result {
                case .success: message = tr("Saved")
                case .failure(let error): problem = error.localizedDescription
                }
            }
            .alert(tr("The file wasn't created"), isPresented: Binding(get: { problem != nil }, set: { if !$0 { problem = nil } })) {
                Button(tr("OK")) {}
            } message: { Text(problem ?? "") }
            .task(id: message) {
                guard message != nil else { return }
                try? await Task.sleep(for: .seconds(2))
                if !Task.isCancelled { message = nil }
            }
            .onDisappear { ExportFile.removeAll() }
        }
    }

    private var available: [ProfileSection] { ProfileSection.allCases.filter(profile.hasData) }
    private var isEmpty: Bool { format != .json && !available.contains(where: sections.contains) }
    private var exporter: PDFExporter { PDFExporter(profile: profile, language: language.wrappedValue, sections: sections) }

    private var language: Binding<DocumentLanguage> {
        Binding(
            get: { DocumentLanguage(rawValue: languageCode) ?? (profile.allFields.map(\.value).joined().isMostlyArabic ? .arabic : .english) },
            set: { languageCode = $0.rawValue }
        )
    }

    private func isIncluded(_ section: ProfileSection) -> Binding<Bool> {
        Binding(get: { sections.contains(section) }, set: { if $0 { sections.insert(section) } else { sections.remove(section) } })
    }

    private func run(_ action: ([URL]) -> Void) {
        do { action(try files()) } catch { problem = error.localizedDescription }
    }

    private func files() throws -> [URL] {
        switch format {
        case .pdf: return [try ExportFile.write(exporter.data(), name: ExportFile.name(for: profile, format: .pdf))]
        case .json: return [try ExportFile.write(JSONExporter.export(profile), name: ExportFile.name(for: profile, format: .json))]
        case .csv:
            return try available.filter(sections.contains).map { section in
                try ExportFile.write(CSVExporter.export(section, of: profile), name: ExportFile.name(for: profile, suffix: section.title(), format: .csv))
            }
        }
    }
}

private struct PDFExportPreview: View {
    let data: Data

    var body: some View {
        PDFDataView(data: data)
            .ignoresSafeArea(edges: .bottom)
            .navigationTitle(tr("Preview"))
            .navigationBarTitleDisplayMode(.inline)
    }
}

struct PDFDataView: UIViewRepresentable {
    let data: Data

    func makeUIView(context: Context) -> PDFView {
        let view = PDFView()
        view.autoScales = true
        view.backgroundColor = .secondarySystemBackground
        view.document = PDFDocument(data: data)
        return view
    }

    func updateUIView(_ view: PDFView, context: Context) {}
}

/// The system share sheet, with WhatsApp, Mail, AirDrop, Print and any other installed app.
struct ShareSheet: UIViewControllerRepresentable {
    let urls: [URL]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: urls, applicationActivities: nil)
    }

    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}
