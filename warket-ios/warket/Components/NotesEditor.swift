import SwiftUI

/// What the notes field and the bar over its keyboard tell each other.
@MainActor @Observable
final class NotesState {
    var active: Set<NoteTool> = []
    var isEmpty = true
    /// Set while the address of a link is being asked for.
    var isAskingLink = false
    @ObservationIgnored weak var field: NotesTextView?
    @ObservationIgnored private var canEdit: Bool?

    /// Decided once, with the note as it was opened: the field doesn't change under someone's fingers.
    func canEdit(_ markdown: String) -> Bool {
        if let canEdit { return canEdit }
        let answer = NoteFormat.canEdit(markdown)
        canEdit = answer
        return answer
    }

    func use(_ tool: NoteTool) {
        Haptics.selection()
        if tool == .link { isAskingLink = true } else { field?.use(tool) }
    }
}

/// Notes with their format in sight and a bar over the keyboard. They're still saved as Markdown.
/// A note with something the editor can't hold, such as a table, is edited as plain Markdown.
struct NotesEditor: View {
    @Binding var markdown: String
    @State private var notes = NotesState()

    var body: some View {
        if notes.canEdit(markdown) {
            NotesField(markdown: $markdown, notes: notes)
                .overlay(alignment: .topLeading) {
                    if notes.isEmpty {
                        Text("Write your notes…")
                            .foregroundStyle(Color(.placeholderText))
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                    }
                }
                .sheet(isPresented: $notes.isAskingLink) {
                    // Back to writing, where it was.
                    _ = notes.field?.becomeFirstResponder()
                } content: {
                    NoteLinkSheet(current: notes.field?.link?.url) { notes.field?.setLink($0) }
                }
        } else {
            VStack(alignment: .leading, spacing: 8) {
                TextField("Notes", text: $markdown, axis: .vertical)
                    .lineLimit(5...14)
                    .accessibilityIdentifier("asset.notes")
                    .fontDesign(.monospaced)
                Text("This note has a table or another format that can only be edited as Markdown.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

private struct NotesField: UIViewRepresentable {
    @Binding var markdown: String
    let notes: NotesState

    /// As tall as what's written, from 5 to 14 lines. From there on it scrolls.
    private static let lines = 5.0...14.0

    func makeUIView(context: Context) -> NotesTextView {
        let field = NotesTextView(frame: .zero, textContainer: nil)
        let source = markdown
        field.open(NoteFormat.lines(from: source) ?? [])
        let opened = field.lines
        notes.isEmpty = field.isBlank
        notes.field = field
        field.onSelection = { [notes] in if notes.active != $0 { notes.active = $0 } }
        field.onChange = { [notes, markdown = $markdown, weak field] lines in
            // Back to how it was opened, it's the same note to the letter.
            markdown.wrappedValue = lines == opened ? source : NoteFormat.markdown(from: lines)
            notes.isEmpty = field?.isBlank ?? true
        }
        field.accessibilityIdentifier = "asset.notes"
        field.accessibilityLabel = String(localized: "Notes")

        let bar = UIHostingConfiguration { FormatBar(notes: notes) }.margins(.all, 0).makeContentView()
        bar.backgroundColor = .clear
        bar.frame.size.height = 58
        bar.autoresizingMask = .flexibleWidth
        field.inputAccessoryView = bar
        return field
    }

    func updateUIView(_ field: NotesTextView, context: Context) {}

    func sizeThatFits(_ proposal: ProposedViewSize, uiView field: NotesTextView, context: Context) -> CGSize? {
        guard let width = proposal.width, width > 0, width.isFinite else { return nil }
        let line = UIFont.preferredFont(forTextStyle: .body, compatibleWith: field.traitCollection).lineHeight
        let (least, most) = (line * Self.lines.lowerBound, line * Self.lines.upperBound)
        let height = field.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude)).height
        // With all of it in sight a finger on the notes moves the whole sheet, not the notes.
        if field.isScrollEnabled != (height > most) {
            field.isScrollEnabled = height > most
            if height <= most { field.contentOffset = .zero }
        }
        return CGSize(width: width, height: min(max(height, least), most).rounded(.up))
    }
}
