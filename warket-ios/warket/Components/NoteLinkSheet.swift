import SwiftUI

/// Asks for the address of a link in the notes, like `AddResourceSheet` does for a resource.
struct NoteLinkSheet: View {
    /// The address it has now, if it's already a link.
    let current: URL?
    /// Nil takes the link away and leaves its words.
    let onSave: (URL?) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var address: String
    @FocusState private var isFocused: Bool

    init(current: URL?, onSave: @escaping (URL?) -> Void) {
        self.current = current
        self.onSave = onSave
        _address = State(initialValue: current?.absoluteString ?? "")
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("URL", text: $address)
                        .accessibilityIdentifier("notes.address")
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)
                        .submitLabel(.done)
                        .focused($isFocused)
                        .onSubmit { if let link { save(link) } }
                }
                if current != nil {
                    Button("Remove Link", role: .destructive) { save(nil) }
                }
            }
            .scrollBounceBehavior(.basedOnSize)
            .navigationTitle(current == nil ? "Add Link" : "Edit Link")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .close) { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(current == nil ? "Add" : "Save", role: .confirm) { if let link { save(link) } }
                        .disabled(link == nil)
                }
            }
            .onAppear { isFocused = true }
            .presentationDetents([.medium])
        }
    }

    private var link: URL? { URL.webLink(from: address) }

    private func save(_ link: URL?) {
        onSave(link)
        Haptics.selection()
        dismiss()
    }
}
