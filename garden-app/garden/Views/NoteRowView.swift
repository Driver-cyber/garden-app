import SwiftUI
import SwiftData

/// A note card: a preview of the note, paragraph by paragraph. Tap it to open
/// the whole note on the writing page (to read, edit or select text).
struct NoteRowView: View {
    @Bindable var note: Note
    let categoryName: String
    var selectionMode: Bool = false
    var isSelected: Bool = false
    var onSelectTap: () -> Void = {}
    var onOpen: () -> Void = {}

    private static let previewParagraphs = 3

    private var paragraphs: [String] {
        note.text
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
    }

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            if selectionMode {
                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(isSelected ? Color.sageDeep : Color.ink3)
                    .padding(.top, 18)
                    .transition(.opacity)
            }

            cardBody
                .opacity(selectionMode && !isSelected ? 0.6 : 1.0)
        }
        .contentShape(Rectangle())
        .onTapGesture {
            if selectionMode { onSelectTap() } else { onOpen() }
        }
        .accessibilityAction(named: selectionMode ? "Select" : "Open") {
            if selectionMode { onSelectTap() } else { onOpen() }
        }
    }

    private var cardBody: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(categoryName)
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(Color.ink3)
                Spacer()
                Text(note.createdAt, format: .dateTime.month(.abbreviated).day().hour().minute())
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(Color.ink3)
            }

            VStack(alignment: .leading, spacing: 10) {
                ForEach(Array(paragraphs.prefix(Self.previewParagraphs).enumerated()), id: \.offset) { _, p in
                    Text(p)
                        .lineLimit(5)
                        .lineSpacing(3)
                        .foregroundStyle(Color.ink)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }

            HStack(spacing: 16) {
                let more = paragraphs.count - Self.previewParagraphs
                if more > 0 {
                    Text("+ \(more) more \(more == 1 ? "paragraph" : "paragraphs")")
                        .font(.system(.caption, design: .monospaced))
                        .foregroundStyle(Color.ink3)
                }
                Spacer()
                if !selectionMode {
                    Button {
                        withAnimation(.spring(response: 0.35, dampingFraction: 0.72)) {
                            note.status = .archived
                        }
                    } label: {
                        Label("Archive", systemImage: "archivebox")
                            .font(.caption)
                            .foregroundStyle(Color.ink2)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .padding(16)
        .background(Color.paper)
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(isSelected ? Color.sageDeep : Color.line,
                        lineWidth: isSelected ? 1.5 : 1)
        )
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }
}
