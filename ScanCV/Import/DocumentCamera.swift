import SwiftUI
import VisionKit

/// Apple's document scanner. The scan is saved as a PDF and read like any other file.
struct DocumentCamera: UIViewControllerRepresentable {
    let onFinish: (Result<URL, Error>?) -> Void

    static var isSupported: Bool { VNDocumentCameraViewController.isSupported }

    func makeCoordinator() -> Coordinator { Coordinator(onFinish: onFinish) }

    func makeUIViewController(context: Context) -> VNDocumentCameraViewController {
        let controller = VNDocumentCameraViewController()
        controller.delegate = context.coordinator
        return controller
    }

    func updateUIViewController(_ controller: VNDocumentCameraViewController, context: Context) {}

    final class Coordinator: NSObject, VNDocumentCameraViewControllerDelegate {
        let onFinish: (Result<URL, Error>?) -> Void
        init(onFinish: @escaping (Result<URL, Error>?) -> Void) { self.onFinish = onFinish }

        func documentCameraViewControllerDidCancel(_ controller: VNDocumentCameraViewController) { onFinish(nil) }

        func documentCameraViewController(_ controller: VNDocumentCameraViewController, didFailWithError error: Error) {
            onFinish(.failure(error))
        }

        func documentCameraViewController(_ controller: VNDocumentCameraViewController, didFinishWith scan: VNDocumentCameraScan) {
            onFinish(Result { try savePDF(scan) })
        }

        private func savePDF(_ scan: VNDocumentCameraScan) throws -> URL {
            let page = CGRect(x: 0, y: 0, width: 595, height: 842)
            let data = UIGraphicsPDFRenderer(bounds: page).pdfData { context in
                for index in 0..<scan.pageCount {
                    let image = scan.imageOfPage(at: index)
                    let scale = min(page.width / image.size.width, page.height / image.size.height)
                    let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
                    context.beginPage()
                    image.draw(in: CGRect(x: (page.width - size.width) / 2, y: (page.height - size.height) / 2, width: size.width, height: size.height))
                }
            }
            let day = Date.now.formatted(.iso8601.year().month().day())
            let url = URL.temporaryDirectory.appending(path: "Scan \(day).pdf")
            try data.write(to: url, options: [.atomic, .completeFileProtection])
            return url
        }
    }
}
