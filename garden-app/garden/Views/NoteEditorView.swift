import SwiftUI
import SwiftData
import UIKit

/// The writing page: a full screen for rambling. Return always makes a new
/// line, and every line break reads as a paragraph (extra space after it), so
/// distinct thoughts separate themselves. The checkmark up top is how a note
/// is kept. A new note is never lost: close it or swipe it away and it waits
/// as a draft for the next time + is tapped.
struct NoteEditorView: View {
    enum Target: Identifiable {
        case new(categoryID: UUID?)
        case existing(Note)

        var id: String {
            switch self {
            case .new: return "new"
            case .existing(let n): return n.id.uuidString
            }
        }
    }

    let target: Target

    @Query(sort: \Category.sortOrder) private var categories: [Category]
    @Environment(\.modelContext) private var modelContext
    @Environment(\.dismiss) private var dismiss

    @AppStorage(NoteDraft.textKey) private var savedDraft: String = ""
    @AppStorage(NoteDraft.categoryKey) private var savedDraftCategory: String = ""

    @State private var text: String = ""
    @State private var original: String = ""
    @State private var categoryID: UUID?
    @State private var originalCategoryID: UUID?
    @State private var didSave = false
    @State private var confirmDiscard = false
    @State private var loaded = false
    @State private var showCategoryManager = false

    private var isNew: Bool { if case .new = target { return true } else { return false } }
    private var trimmed: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var isDirty: Bool { text != original || categoryID != originalCategoryID }

    var body: some View {
        NavigationStack {
            ZStack(alignment: .topLeading) {
                Color.paper.ignoresSafeArea()
                VStack(alignment: .leading, spacing: 0) {
                    header
                    ZStack(alignment: .topLeading) {
                        JournalTextView(text: $text, autofocus: isNew)
                        if text.isEmpty {
                            Text(isNew ? "Let it flow…" : "Empty note")
                                .font(.custom("InstrumentSerif-Italic", size: 26))
                                .foregroundStyle(Color.ink3)
                                .padding(.horizontal, 20)
                                .padding(.top, 8)
                                .allowsHitTesting(false)
                        }
                    }
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button { close() } label: {
                        Image(systemName: "xmark")
                    }
                    .tint(Color.ink2)
                    .accessibilityLabel(isNew ? "Close and keep draft" : "Close")
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button { save() } label: {
                        Image(systemName: "checkmark").fontWeight(.semibold)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Color.sageDeep)
                    .disabled(trimmed.isEmpty || categoryID == nil)
                    .accessibilityLabel(isNew ? "Add note" : "Save note")
                }
            }
            .sheet(isPresented: $showCategoryManager) { CategoryManagerSheet() }
            .confirmationDialog("Discard your changes?", isPresented: $confirmDiscard, titleVisibility: .visible) {
                Button("Save changes") { save() }
                Button("Discard changes", role: .destructive) { didSave = true; dismiss() }
                Button("Keep editing", role: .cancel) {}
            }
        }
        .presentationDetents([.large])
        .presentationBackground(Color.paper)
        .interactiveDismissDisabled(!isNew && isDirty)
        .onAppear(perform: load)
        .onDisappear {
            // swiped away or closed: a new note waits as a draft
            guard isNew, !didSave else { return }
            savedDraft = trimmed.isEmpty ? "" : text
            savedDraftCategory = trimmed.isEmpty ? "" : (categoryID?.uuidString ?? "")
        }
    }

    // MARK: header: when · category

    private var header: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(dateLine)
                .font(.system(.caption, design: .monospaced))
                .foregroundStyle(Color.ink3)
            Spacer()
            Menu {
                ForEach(categories) { cat in
                    Button {
                        categoryID = cat.id
                    } label: {
                        if cat.id == categoryID { Label(cat.name, systemImage: "checkmark") } else { Text(cat.name) }
                    }
                }
                Divider()
                Button {
                    showCategoryManager = true
                } label: {
                    Label("Manage categories…", systemImage: "pencil")
                }
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "tag")
                    Text(categoryName)
                    Image(systemName: "chevron.down").font(.caption2)
                }
                .font(.subheadline)
                .foregroundStyle(Color.ink2)
                .padding(.horizontal, 12).padding(.vertical, 6)
                .background(Capsule().fill(Color.sageTint))
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 4)
        .padding(.bottom, 8)
    }

    private var dateLine: String {
        let date: Date
        if case .existing(let n) = target { date = n.createdAt } else { date = Date() }
        return date.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day().hour().minute())
    }

    private var categoryName: String {
        categories.first(where: { $0.id == categoryID })?.name ?? "Category"
    }

    // MARK: actions

    private func load() {
        guard !loaded else { return }
        loaded = true
        switch target {
        case .existing(let note):
            text = note.text
            categoryID = note.categoryID
        case .new(let filterID):
            text = savedDraft
            let draftCat = UUID(uuidString: savedDraftCategory)
            categoryID = [draftCat, filterID, inboxID, tbdID, categories.first?.id]
                .compactMap { $0 }
                .first { id in categories.contains(where: { $0.id == id }) }
        }
        original = text
        originalCategoryID = categoryID
    }

    private func close() {
        if !isNew && isDirty { confirmDiscard = true } else { dismiss() }
    }

    private func save() {
        guard !trimmed.isEmpty, let cid = categoryID else { return }
        switch target {
        case .new:
            modelContext.insert(Note(categoryID: cid, text: trimmed))
            savedDraft = ""
            savedDraftCategory = ""
        case .existing(let note):
            note.text = trimmed
            note.categoryID = cid
        }
        didSave = true
        // The widget reads the store file directly: save before nudging it.
        try? modelContext.save()
        InboxCountStore.refresh(in: modelContext)
        UIImpactFeedbackGenerator(style: .soft).impactOccurred()
        dismiss()
    }

    private var inboxID: UUID? { categories.first(where: { $0.name == "Inbox" })?.id }
    private var tbdID: UUID? {
        UserDefaults.standard.string(forKey: "garden.tbd.categoryID").flatMap(UUID.init(uuidString:))
    }
}

enum NoteDraft {
    static let textKey = "garden.composeDraft"
    static let categoryKey = "garden.composeDraftCategory"
}

// MARK: - the text view: UITextView, for real paragraph spacing

struct JournalTextView: UIViewRepresentable {
    @Binding var text: String
    var autofocus: Bool

    static var attributes: [NSAttributedString.Key: Any] {
        let p = NSMutableParagraphStyle()
        p.lineSpacing = 4
        p.paragraphSpacing = 14       // each line break reads as a new paragraph
        return [
            .font: UIFontMetrics(forTextStyle: .body).scaledFont(for: .systemFont(ofSize: 18)),
            .foregroundColor: UIColor(named: "ink") ?? .label,
            .paragraphStyle: p,
        ]
    }

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeUIView(context: Context) -> UITextView {
        let tv = UITextView()
        tv.delegate = context.coordinator
        tv.backgroundColor = .clear
        tv.adjustsFontForContentSizeCategory = true
        tv.textContainerInset = UIEdgeInsets(top: 8, left: 20, bottom: 80, right: 20)
        tv.textContainer.lineFragmentPadding = 0
        tv.keyboardDismissMode = .interactive
        tv.alwaysBounceVertical = true
        tv.tintColor = UIColor(named: "sageDeep")
        tv.autocapitalizationType = .sentences
        tv.typingAttributes = Self.attributes
        tv.attributedText = NSAttributedString(string: text, attributes: Self.attributes)
        if autofocus {
            DispatchQueue.main.async { tv.becomeFirstResponder() }
        }
        return tv
    }

    func updateUIView(_ tv: UITextView, context: Context) {
        if tv.text != text {
            tv.attributedText = NSAttributedString(string: text, attributes: Self.attributes)
        }
        tv.typingAttributes = Self.attributes
    }

    final class Coordinator: NSObject, UITextViewDelegate {
        var parent: JournalTextView
        init(_ parent: JournalTextView) { self.parent = parent }
        func textViewDidChange(_ tv: UITextView) { parent.text = tv.text }
    }
}

// MARK: - the round + in the corner

struct NewNoteButton: View {
    var hasDraft: Bool
    let action: () -> Void

    var body: some View {
        Button {
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
            action()
        } label: {
            Image(systemName: hasDraft ? "pencil.line" : "plus")
                .font(.system(size: 24, weight: .semibold))
                .foregroundStyle(Color.bg)
                .contentTransition(.symbolEffect(.replace))
                .frame(width: 58, height: 58)
                .background(Circle().fill(Color.sageDeep))
                .shadow(color: .black.opacity(0.28), radius: 12, y: 6)
        }
        .buttonStyle(FabPress())
        .accessibilityLabel(hasDraft ? "Continue draft" : "New note")
    }
}

private struct FabPress: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.92 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.6), value: configuration.isPressed)
    }
}
