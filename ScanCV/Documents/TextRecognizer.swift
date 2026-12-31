import CoreGraphics
import Vision

/// On-device OCR for Arabic and English.
enum TextRecognizer {
    static func recognize(_ image: CGImage?) throws -> String {
        guard let image else { throw DocumentError.damaged }
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.usesLanguageCorrection = true
        request.automaticallyDetectsLanguage = true
        let supported = (try? request.supportedRecognitionLanguages()) ?? []
        request.recognitionLanguages = ["ar-SA", "en-US"].filter(supported.contains)
        do {
            try VNImageRequestHandler(cgImage: image).perform([request])
        } catch {
            throw DocumentError.ocrFailed
        }
        let lines = (request.results ?? []).compactMap { observation in
            observation.topCandidates(1).first.map { TextBox(text: $0.string, frame: observation.boundingBox) }
        }
        return ReadingOrder.text(from: lines)
    }
}

/// A line of text and its place on the page, from 0 to 1 with the origin at the bottom left.
struct TextBox {
    let text: String
    let frame: CGRect
}

/// Puts recognized lines in the order a person reads them, including two-column CVs.
enum ReadingOrder {
    static func text(from boxes: [TextBox]) -> String {
        guard !boxes.isEmpty else { return "" }
        let isRightToLeft = boxes.map(\.text).joined().isMostlyArabic
        let sorted = boxes.sorted { $0.frame.midY > $1.frame.midY }
        guard let gutter = gutter(in: sorted) else { return rows(sorted, isRightToLeft).joined(separator: "\n") }

        var output: [String] = [], left: [TextBox] = [], right: [TextBox] = []
        func flush() {
            output += isRightToLeft ? rows(right, true) + rows(left, true) : rows(left, false) + rows(right, false)
            left = []; right = []
        }
        for box in sorted {
            if box.frame.minX < gutter, box.frame.maxX > gutter {
                flush()
                output.append(box.text)
            } else if box.frame.midX < gutter {
                left.append(box)
            } else {
                right.append(box)
            }
        }
        flush()
        return output.joined(separator: "\n")
    }

    /// Finds an empty vertical strip with plenty of text on both sides.
    private static func gutter(in boxes: [TextBox]) -> CGFloat? {
        guard boxes.count >= 12 else { return nil }
        var best: [CGFloat] = [], fewest = Int.max
        for step in 25...75 {
            let x = CGFloat(step) / 100
            let left = boxes.filter { $0.frame.maxX <= x }.count
            let right = boxes.filter { $0.frame.minX >= x }.count
            let crossing = boxes.count - left - right
            guard crossing * 6 <= boxes.count, left * 4 >= boxes.count, right * 4 >= boxes.count else { continue }
            if crossing < fewest {
                fewest = crossing
                best = []
            }
            if crossing == fewest { best.append(x) }
        }
        return best.isEmpty ? nil : best[best.count / 2]
    }

    /// Joins pieces that sit on the same line, such as a job title and its dates.
    private static func rows(_ boxes: [TextBox], _ isRightToLeft: Bool) -> [String] {
        var rows: [[TextBox]] = []
        for box in boxes {
            if let first = rows.last?.first, abs(first.frame.midY - box.frame.midY) < min(first.frame.height, box.frame.height) * 0.5 {
                rows[rows.count - 1].append(box)
            } else {
                rows.append([box])
            }
        }
        return rows.map { row in
            row.sorted { isRightToLeft ? $0.frame.midX > $1.frame.midX : $0.frame.midX < $1.frame.midX }
                .map(\.text).joined(separator: "\t")
        }
    }
}
