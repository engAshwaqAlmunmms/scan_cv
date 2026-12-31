import PDFKit
import QuickLook
import SwiftUI

/// Shows the original file. PDFs can jump to and highlight the text a value came from.
struct DocumentPreview: View {
    let url: URL
    var highlight: String?

    var body: some View {
        if DocumentKind(url: url) == .pdf {
            PDFPreview(url: url, highlight: highlight)
        } else {
            QuickLookPreview(url: url)
        }
    }
}

struct PDFPreview: View {
    let url: URL
    var highlight: String?
    @State private var page = 1
    @State private var pageCount = 1
    @State private var move: Move?

    struct Move: Equatable {
        enum Kind { case next, previous, zoomIn, zoomOut }
        let id = UUID()
        let kind: Kind
    }

    var body: some View {
        PDFViewer(url: url, highlight: highlight, move: move, page: $page, pageCount: $pageCount)
            .safeAreaInset(edge: .bottom) { controls }
    }

    private var controls: some View {
        HStack(spacing: 20) {
            if pageCount > 1 {
                button(tr("Previous page"), "chevron.backward", .previous).disabled(page <= 1)
                Text("\(page) / \(pageCount)").font(.subheadline).monospacedDigit().environment(\.layoutDirection, .leftToRight)
                button(tr("Next page"), "chevron.forward", .next).disabled(page >= pageCount)
                Divider().frame(height: 20)
            }
            button(tr("Zoom out"), "minus.magnifyingglass", .zoomOut)
            button(tr("Zoom in"), "plus.magnifyingglass", .zoomIn)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 6)
        .background(.regularMaterial, in: Capsule())
        .padding(.bottom, 8)
    }

    private func button(_ title: String, _ symbol: String, _ kind: Move.Kind) -> some View {
        Button { move = Move(kind: kind) } label: {
            Label(title, systemImage: symbol).labelStyle(.iconOnly).frame(minWidth: 32, minHeight: 36)
        }
    }
}

private struct PDFViewer: UIViewRepresentable {
    let url: URL
    let highlight: String?
    let move: PDFPreview.Move?
    @Binding var page: Int
    @Binding var pageCount: Int

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> PDFView {
        let view = PDFView()
        view.autoScales = true
        view.displayMode = .singlePageContinuous
        view.backgroundColor = .secondarySystemBackground
        view.document = PDFDocument(url: url)
        let count = view.document?.pageCount ?? 1
        let page = $page, pageCount = $pageCount
        Task { @MainActor in pageCount.wrappedValue = count }
        context.coordinator.observer = NotificationCenter.default.addObserver(forName: .PDFViewPageChanged, object: view, queue: .main) { [weak view] _ in
            guard let view, let current = view.currentPage, let index = view.document?.index(for: current) else { return }
            page.wrappedValue = index + 1
        }
        return view
    }

    func updateUIView(_ view: PDFView, context: Context) {
        let coordinator = context.coordinator
        if let move, move != coordinator.lastMove {
            coordinator.lastMove = move
            switch move.kind {
            case .next: view.goToNextPage(nil)
            case .previous: view.goToPreviousPage(nil)
            case .zoomIn: view.zoomIn(nil)
            case .zoomOut: view.zoomOut(nil)
            }
        }
        if highlight != coordinator.lastHighlight {
            coordinator.lastHighlight = highlight
            show(highlight, in: view)
        }
    }

    private func show(_ text: String?, in view: PDFView) {
        view.highlightedSelections = nil
        guard let text, let document = view.document else { return }
        // Line breaks differ between the page and the extracted text, so fall back to the first words.
        let short = text.split(separator: " ").prefix(5).joined(separator: " ")
        guard let match = [text, short].lazy.compactMap({ document.findString($0, withOptions: .caseInsensitive).first }).first else { return }
        match.color = UIColor.systemYellow.withAlphaComponent(0.5)
        view.highlightedSelections = [match]
        view.go(to: match)
    }

    final class Coordinator {
        var lastMove: PDFPreview.Move?
        var lastHighlight: String?
        var observer: NSObjectProtocol?

        deinit { if let observer { NotificationCenter.default.removeObserver(observer) } }
    }
}

private struct QuickLookPreview: UIViewControllerRepresentable {
    let url: URL

    func makeCoordinator() -> Coordinator { Coordinator(url: url) }

    func makeUIViewController(context: Context) -> QLPreviewController {
        let controller = QLPreviewController()
        controller.dataSource = context.coordinator
        return controller
    }

    func updateUIViewController(_ controller: QLPreviewController, context: Context) {}

    final class Coordinator: NSObject, QLPreviewControllerDataSource {
        let url: URL
        init(url: URL) { self.url = url }
        func numberOfPreviewItems(in controller: QLPreviewController) -> Int { 1 }
        func previewController(_ controller: QLPreviewController, previewItemAt index: Int) -> QLPreviewItem { url as NSURL }
    }
}
