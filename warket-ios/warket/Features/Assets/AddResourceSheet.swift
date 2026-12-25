import SwiftUI

extension Resource {
    /// Build a Resource from a raw URL, deriving the favicon from the host
    /// (matching the web app's Google s2 favicon URL). Adds https:// if missing.
    static func make(title: String, url rawURL: String) -> Resource {
        var url = rawURL.trimmingCharacters(in: .whitespaces)
        if !url.isEmpty, !url.contains("://") { url = "https://" + url }
        let host = URL(string: url)?.host() ?? ""
        let favicon = host.isEmpty ? "" : "https://www.google.com/s2/favicons?domain=\(host)&sz=32"
        return Resource(title: title.trimmingCharacters(in: .whitespaces), url: url, favicon: favicon)
    }
}

/// Add a single resource link (URL + optional title). Favicon is derived on add. The title is read
/// from the page when the URL is done, or at the latest on Add: the address is only the name of a
/// link when the page gives no title.
struct AddResourceSheet: View {
    let onAdd: (Resource) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var url = ""
    @State private var title = ""
    @State private var fetching = false
    @State private var fetchTask: Task<Void, Never>?
    /// The last title read from a page, and which one, to tell it from a title someone wrote.
    @State private var fetched: (title: String, url: String)?
    @State private var addTask: Task<Void, Never>?
    @FocusState private var isEditingURL: Bool
    @FocusState private var isEditingTitle: Bool

    /// How long Add waits for a title before saving the link without it.
    private static let longestWait = 8.0

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("URL", text: $url)
                        .accessibilityIdentifier("resource.url")
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .keyboardType(.URL)
                        .submitLabel(.done)
                        .focused($isEditingURL)
                        .onChange(of: isEditingURL) { _, isEditing in
                            if !isEditing { autofillTitle() }
                        }
                    HStack {
                        TextField(showsSkeleton ? "" : "Title (optional)", text: $title)
                            .focused($isEditingTitle)
                            .onChange(of: isEditingTitle) { _, isEditing in
                                if !isEditing { autofillTitle() } // left empty after all
                            }
                            .accessibilityIdentifier("resource.title")
                            .overlay(alignment: .leading) {
                                if showsSkeleton { SkeletonLine(width: 180).skeleton() }
                            }
                        if !url.trimmingCharacters(in: .whitespaces).isEmpty {
                            Button("Fetch Title", systemImage: "arrow.down.circle") { autofillTitle(force: true) }
                                .labelStyle(.iconOnly)
                                .buttonStyle(.borderless)
                                .disabled(fetching)
                        }
                    }
                } footer: {
                    Text("If you leave the title empty, it's taken from the page.")
                }
                .disabled(addTask != nil)
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollDismissesKeyboard(.interactively)
            .navigationTitle("Add Resource")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(role: .close) {
                        addTask?.cancel() // now, not once it's gone: a title arriving meanwhile would add it
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add", role: .confirm) { addTask = Task { await add() } }
                        .disabled(!isValidLink || addTask != nil)
                }
            }
            .onDisappear {
                fetchTask?.cancel()
                addTask?.cancel() // closed while it waited: the link isn't added
            }
            .interactiveDismissDisabled(addTask != nil)
            .presentationDetents([.medium])
        }
    }

    /// True when the text, after `Resource.make` adds https:// if needed, is a web
    /// address with a real host name (so "hello" or "tel:123" can't be saved as links).
    private var isValidLink: Bool {
        let candidate = Resource.make(title: "", url: url).url
        guard !candidate.contains(where: \.isWhitespace),
              let parsed = URL(string: candidate), parsed.isWebLink,
              let host = parsed.host(), host.contains(".")
        else { return false }
        return true
    }

    /// A grey line where the title will be, never over what someone is writing.
    private var showsSkeleton: Bool {
        (fetching || addTask != nil) && title.isEmpty && !isEditingTitle
    }

    /// Nothing written, or a title read from another address that was changed since.
    private var needsTitle: Bool {
        let current = title.trimmingCharacters(in: .whitespaces)
        if current.isEmpty { return true }
        guard let fetched else { return false }
        return current == fetched.title && fetched.url != url.trimmingCharacters(in: .whitespaces)
    }

    /// Adds the link, first waiting for its title if it has none.
    private func add() async {
        let address = url.trimmingCharacters(in: .whitespaces)
        var name = title.trimmingCharacters(in: .whitespaces)
        if needsTitle {
            fetchTask?.cancel()
            fetching = false
            name = await TitleFetcher.fetch(address, within: Self.longestWait) ?? ""
            if Task.isCancelled { return }
        }
        onAdd(Resource.make(title: name.isEmpty ? address : name, url: address))
        Haptics.selection()
        dismiss()
    }

    /// Fetch the page title for the entered URL. Auto-fill never overwrites a title someone
    /// wrote; the manual button (`force`) always replaces it. Single-flight:
    /// a new request cancels the previous so an overlapping fetch can't clobber
    /// the result or leave the grey line stuck.
    private func autofillTitle(force: Bool = false) {
        let address = url.trimmingCharacters(in: .whitespaces)
        guard isValidLink, addTask == nil, force || needsTitle else { return }

        fetchTask?.cancel()
        fetchTask = Task { @MainActor in
            fetching = true
            let found = await TitleFetcher.fetch(address)
            if Task.isCancelled { return }
            fetching = false

            guard let found, address == url.trimmingCharacters(in: .whitespaces) else { return }
            // Never under the fingers of someone who's about to write their own.
            if force || (needsTitle && !isEditingTitle) {
                title = found
                fetched = (found, address)
                Haptics.selection()
            }
        }
    }
}
