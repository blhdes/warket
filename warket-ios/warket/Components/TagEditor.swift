import SwiftUI

/// Editable set of tags: type + Add to append, tap a tag's ✕ to remove.
/// Tags are lowercased and de-duplicated, matching the web app. The parent owns the text being
/// typed, so a tag nobody pressed Add for is still saved (see `adding`).
struct TagEditor: View {
    @Binding var tags: [String]
    @Binding var draft: String

    /// `tags` plus the one still being typed, if it is a new one.
    static func adding(_ draft: String, to tags: [String]) -> [String] {
        let tag = draft.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !tag.isEmpty, !tags.contains(tag) else { return tags }
        return tags + [tag]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if !tags.isEmpty {
                FlowLayout(spacing: 8) {
                    ForEach(tags, id: \.self) { tag in
                        HStack(spacing: 4) {
                            Text(tag)
                                .font(.subheadline)
                            Button {
                                tags.removeAll { $0 == tag }
                                Haptics.impact(.light)
                            } label: {
                                Image(systemName: "xmark.circle.fill")
                                    .symbolRenderingMode(.hierarchical)
                                    .foregroundStyle(.secondary)
                            }
                            .buttonStyle(.borderless)
                            .accessibilityLabel("Remove \(tag)")
                        }
                        .padding(.leading, 10)
                        .padding(.trailing, 6)
                        .padding(.vertical, 4)
                        .background(.fill.secondary, in: .capsule)
                    }
                }
            }

            HStack(spacing: 8) {
                TextField("Add tag", text: $draft)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.done)
                    .accessibilityIdentifier("tag.draft")
                    .onSubmit(add)
                Button("Add", action: add)
                    .buttonStyle(.borderless)
                    .disabled(trimmed.isEmpty)
                    .accessibilityIdentifier("tag.add")
            }
        }
    }

    private var trimmed: String { draft.trimmingCharacters(in: .whitespacesAndNewlines) }

    private func add() {
        let updated = Self.adding(draft, to: tags)
        draft = ""
        guard updated != tags else { return }
        tags = updated
        Haptics.selection()
    }
}
