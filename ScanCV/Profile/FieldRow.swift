import SwiftUI
import UIKit

/// Lets the review screen jump to the place in the original file a value was read from.
struct ShowSourceAction {
    let show: (String) -> Void
}

extension EnvironmentValues {
    @Entry var showSource: ShowSourceAction?
}

struct FieldRow: View {
    let label: String
    var style = FieldStyle.line
    @Binding var field: Field
    @Environment(\.showSource) private var showSource
    @FocusState private var isFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if !label.isEmpty {
                HStack(spacing: 8) {
                    Text(label).font(.footnote).foregroundStyle(.secondary)
                    Spacer(minLength: 0)
                    ConfidenceBadge(field: field)
                }
            }
            HStack(alignment: .firstTextBaseline) {
                TextField(label.isEmpty ? tr("Write here") : tr("Not found"), text: text, axis: .vertical)
                    .focused($isFocused)
                    .lineLimit(1...(style == .multiline ? 14 : 6))
                    .keyboardType(keyboard)
                    .textInputAutocapitalization(isTechnical ? .never : .sentences)
                    .autocorrectionDisabled(isTechnical || style == .line)
                    .environment(\.layoutDirection, direction)
                    .multilineTextAlignment(direction == AppLanguage.current.layoutDirection ? .leading : .trailing)
                    .accessibilityLabel(label)
                if label.isEmpty { ConfidenceBadge(field: field) }
            }
            if field.needsReview, !isFocused {
                HStack(spacing: 16) {
                    Button { field.confirm() } label: { Label(tr("Looks right"), systemImage: "checkmark") }
                    if let source = field.source, let showSource {
                        Button { showSource.show(source) } label: { Label(tr("Show in CV"), systemImage: "text.magnifyingglass") }
                    }
                }
                .font(.footnote.weight(.medium))
                .buttonStyle(.borderless)
                .padding(.top, 2)
            }
        }
        .padding(.vertical, 4)
        .contextMenu {
            if !field.isEmpty {
                Button { UIPasteboard.general.string = field.value } label: { Label(tr("Copy"), systemImage: "doc.on.doc") }
            }
            if let source = field.source, let showSource {
                Button { showSource.show(source) } label: { Label(tr("Show in CV"), systemImage: "text.magnifyingglass") }
            }
        }
    }

    private var text: Binding<String> {
        Binding(get: { field.value }, set: { field.edit($0) })
    }

    private var isTechnical: Bool { [.email, .url, .phone, .date, .number].contains(style) }

    /// Links, emails and phone numbers always read left to right; other text follows its own language.
    private var direction: LayoutDirection {
        if isTechnical { return field.isEmpty ? AppLanguage.current.layoutDirection : .leftToRight }
        if field.isEmpty { return AppLanguage.current.layoutDirection }
        return field.value.isMostlyArabic ? .rightToLeft : .leftToRight
    }

    private var keyboard: UIKeyboardType {
        switch style {
        case .email: .emailAddress
        case .phone: .phonePad
        case .url: .URL
        case .date, .number: .numbersAndPunctuation
        default: .default
        }
    }
}

struct ConfidenceBadge: View {
    let field: Field

    var body: some View {
        if !field.isEmpty, field.origin != .user {
            HStack(spacing: 4) {
                Image(systemName: symbol)
                Text(text)
            }
            .font(.caption.weight(.medium))
            .monospacedDigit()
            .foregroundStyle(field.needsReview ? Theme.review : Color.secondary)
            .fixedSize()
            .accessibilityElement(children: .combine)
        }
    }

    private var symbol: String {
        if field.isConfirmed { return "checkmark.seal" }
        switch field.origin {
        case .suggested: return "sparkles"
        case .calculated: return "function"
        default: return field.needsReview ? "exclamationmark.circle" : "checkmark.circle"
        }
    }

    private var text: String {
        if field.isConfirmed { return tr("Confirmed") }
        switch field.origin {
        case .suggested: return tr("AI suggestion")
        case .calculated: return tr("Calculated")
        default: return "\(Int((field.confidence * 100).rounded()))%"
        }
    }
}
