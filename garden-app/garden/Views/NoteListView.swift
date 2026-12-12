import SwiftUI
import SwiftData

struct NoteListView: View {
    let selectedCategoryID: UUID?
    let searchQuery: String
    var selectionMode: Bool = false
    @Binding var selectedNoteIDs: Set<UUID>
    var onOpen: (Note) -> Void = { _ in }

    @Query(sort: \Note.createdAt, order: .reverse) private var allNotes: [Note]
    @Query(sort: \Category.sortOrder) private var categories: [Category]

    @State private var archivedExpanded: Bool = false

    private var inSelectedCategory: (Note) -> Bool {
        { note in
            guard let cid = selectedCategoryID else { return true }
            return note.categoryID == cid
        }
    }

    private var matchesSearch: (Note) -> Bool {
        { note in
            let q = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !q.isEmpty else { return true }
            return note.text.localizedCaseInsensitiveContains(q)
        }
    }

    private var active: [Note] {
        allNotes.filter { $0.status == .active && inSelectedCategory($0) && matchesSearch($0) }
    }

    private var archived: [Note] {
        allNotes.filter { $0.status == .archived && inSelectedCategory($0) && matchesSearch($0) }
    }

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 10) {
                if active.isEmpty && archived.isEmpty {
                    Text(emptyMessage)
                        .font(.custom("InstrumentSerif-Italic", size: 22))
                        .foregroundStyle(Color.ink3)
                        .padding(.top, 40)
                } else {
                    ForEach(active) { note in
                        NoteRowView(
                            note: note,
                            categoryName: categoryName(for: note),
                            selectionMode: selectionMode,
                            isSelected: selectedNoteIDs.contains(note.id),
                            onSelectTap: { toggle(note.id) },
                            onOpen: { onOpen(note) }
                        )
                    }
                    if !selectionMode {
                        ArchivedNotesSection(
                            archived: archived,
                            categoryName: categoryName(for:),
                            isExpanded: $archivedExpanded
                        )
                    }
                }
            }
            .padding(14)
            .padding(.bottom, 76)   // clear of the round + in the corner
        }
        .scrollDismissesKeyboard(.interactively)
        .animation(.spring(response: 0.35, dampingFraction: 0.78), value: selectionMode)
    }

    private var emptyMessage: String {
        let q = searchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        return q.isEmpty ? "No notes yet" : "Nothing matches \u{201C}\(q)\u{201D}"
    }

    private func categoryName(for note: Note) -> String {
        categories.first(where: { $0.id == note.categoryID })?.name ?? "—"
    }

    private func toggle(_ id: UUID) {
        if selectedNoteIDs.contains(id) {
            selectedNoteIDs.remove(id)
        } else {
            selectedNoteIDs.insert(id)
        }
    }
}
