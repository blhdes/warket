import os
import SwiftUI
import UIKit

/// Assets in one list, as a native List with full CRUD: add/edit/delete,
/// search, tag filtering, and drag-reorder.
struct AssetsView: View {
    let list: VaultList
    let repo: VaultRepository
    var readOnly = false

    @State private var assets: [Asset] = []
    @State private var phase: Phase = .loading
    @State private var search = ""
    @State private var activeTag: String?

    @State private var showingCreate = false
    @State private var editing: Asset?
    @State private var pendingDelete: Asset?
    @State private var reloadToken = UUID()
    @State private var reorderTask: Task<Void, Never>?
    @State private var alert: ScreenAlert?

    @Namespace private var zoom

    private enum Phase: Equatable { case loading, loaded, failed(String) }

    var body: some View {
        content
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(.systemGroupedBackground))
        .navigationTitle(list.name)
        .readOnlySubtitle(readOnly)
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $search, prompt: "Search assets")
        .toolbar { toolbarContent }
        .task(id: reloadToken) { await load() }
        // No pull to refresh, because of its wheel: coming back to the app brings what changed elsewhere.
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.willEnterForegroundNotification)) { _ in
            Task { await reloadQuietly() }
        }
        .navigationDestination(for: Asset.self) { asset in
            AssetDetailView(asset: asset, repo: repo, readOnly: readOnly) { reloadToken = UUID() }
        }
        .sheet(isPresented: $showingCreate) {
            AssetEditorSheet(mode: .create) { draft in try await createAsset(draft) }
                .navigationTransition(.zoom(sourceID: "newAsset", in: zoom))
        }
        .sheet(item: $editing) { asset in
            AssetEditorSheet(mode: .edit(asset)) { draft in try await updateAsset(asset, draft) }
        }
        .screenAlert($alert)
    }

    // MARK: - Content

    @ViewBuilder
    private var content: some View {
        switch phase {
        case .loading:
            AssetsSkeleton()

        case .failed(let message):
            ContentUnavailableView {
                Label("Couldn't Load Assets", systemImage: "exclamationmark.triangle")
            } description: {
                Text(message)
            } actions: {
                Button("Try Again") {
                    phase = .loading
                    Task { await load() }
                }
                .buttonStyle(.bordered)
            }

        case .loaded:
            let filtered = filteredAssets
            if filtered.isEmpty {
                emptyState
            } else {
                assetList(filtered)
            }
        }
    }

    /// On each row, so that the question points at the one it would delete.
    private func askingToDelete(_ asset: Asset, _ view: some View) -> some View {
        view.confirmationDialog(
            "Delete \u{201C}\(asset.name)\u{201D}?",
            isPresented: Binding { pendingDelete?.id == asset.id } set: { if !$0 { pendingDelete = nil } },
            titleVisibility: .visible
        ) {
            Button("Delete Asset", role: .destructive) { Task { await delete(asset) } }
            Button("Cancel", role: .cancel) {}
        }
    }

    private func assetList(_ filtered: [Asset]) -> some View {
        List {
            ForEach(filtered) { asset in
                askingToDelete(asset, NavigationLink(value: asset) {
                    AssetRow(asset: asset)
                })
                .accessibilityIdentifier("assets.row")
                .swipeActions(edge: .trailing) {
                    if !readOnly {
                        // Red without the destructive role, which takes the row away before asking.
                        Button { pendingDelete = asset } label: {
                            Label("Delete", systemImage: "trash")
                        }
                        .tint(.red)
                        Button { editing = asset } label: {
                            Label("Edit", systemImage: "pencil")
                        }
                        .tint(.accentColor)
                    }
                }
            }
            .onMove(perform: (readOnly || isFiltered) ? nil : move)
        }
        .listStyle(.insetGrouped)
        .scrollBounceBehavior(.basedOnSize)
    }

    @ViewBuilder
    private var emptyState: some View {
        if assets.isEmpty {
            ContentUnavailableView("No Assets Yet", systemImage: "tray",
                                   description: Text("Tap + to add your first asset."))
        } else {
            ContentUnavailableView {
                Label("No Matches", systemImage: "magnifyingglass")
            } description: {
                Text("Try a different search or tag.")
            } actions: {
                Button("Show All") { search = ""; activeTag = nil }
            }
        }
    }

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        if !readOnly {
            ToolbarItem(placement: .topBarTrailing) { EditButton() }
        }
        if !allTags.isEmpty {
            ToolbarSpacer(.fixed, placement: .topBarTrailing)
            ToolbarItem(placement: .topBarTrailing) {
                TagFilterMenu(tags: allTags, selection: $activeTag)
            }
        }
        DefaultToolbarItem(kind: .search, placement: .bottomBar)
        if !readOnly {
            ToolbarSpacer(.fixed, placement: .bottomBar)
            ToolbarItem(placement: .bottomBar) {
                Button("New Asset", systemImage: "plus") { showingCreate = true }
            }
            .matchedTransitionSource(id: "newAsset", in: zoom)
        }
    }

    // MARK: - Derived

    private var isFiltered: Bool {
        !search.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || activeTag != nil
    }

    private var allTags: [String] {
        Set(assets.flatMap(\.tags)).sorted()
    }

    private var filteredAssets: [Asset] {
        var result = assets
        let query = search.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if !query.isEmpty {
            result = result.filter {
                $0.name.lowercased().contains(query)
                    || $0.ticker.lowercased().contains(query)
                    || $0.summary.lowercased().contains(query)
            }
        }
        if let tag = activeTag {
            result = result.filter { $0.tags.contains(tag) }
        }
        return result
    }

    // MARK: - Actions

    private func load() async {
        do {
            assets = try await repo.fetchAssets(listId: list.id)
            phase = .loaded
        } catch is CancellationError {
            return // the screen closed or a newer load replaced this one
        } catch {
            phase = .failed(error.userMessage)
        }
    }

    /// With assets on screen, a failure leaves them there. Without them it's a load like any other.
    private func reloadQuietly() async {
        guard phase == .loaded else { return await load() }
        do {
            assets = try await repo.fetchAssets(listId: list.id)
        } catch {
            Logger.api.error("Quiet reload of the assets failed: \(error.localizedDescription)")
        }
    }

    /// Throws so the editor sheet can stay open and show the error.
    private func createAsset(_ draft: AssetDraft) async throws {
        do {
            try await repo.addAsset(
                listId: list.id,
                name: draft.name,
                ticker: draft.ticker,
                summary: draft.summary,
                description: draft.description,
                tags: draft.tags,
                resources: draft.resources,
                imageUrl: draft.imageUrl.isEmpty ? nil : draft.imageUrl
            )
        } catch {
            Haptics.error()
            throw error
        }
        Haptics.success()
        await load()
    }

    private func updateAsset(_ original: Asset, _ draft: AssetDraft) async throws {
        do {
            try await repo.updateAsset(id: original.id, fields: AssetUpdate(
                name: draft.name, ticker: draft.ticker, summary: draft.summary,
                description: draft.description, tags: draft.tags,
                resources: draft.resources, image_url: draft.imageUrl
            ))
        } catch {
            Haptics.error()
            throw error
        }
        Haptics.success()
        await load()
    }

    private func delete(_ asset: Asset) async {
        do {
            try await repo.deleteAsset(id: asset.id)
            Haptics.success()
            pendingDelete = nil
            await load()
        } catch {
            Haptics.error()
            alert = ScreenAlert(title: "Couldn't Delete Asset", message: error.userMessage)
        }
    }

    private func move(from source: IndexSet, to destination: Int) {
        assets.move(fromOffsets: source, toOffset: destination)
        Haptics.impact(.light)
        let ids = assets.map(\.id)
        reorderTask?.cancel()
        reorderTask = Task {
            do {
                try await repo.reorderAssets(listId: list.id, ids: ids)
            } catch {
                // Cancelled means a newer drag replaced this one and will save the order itself.
                guard !Task.isCancelled else { return }
                Haptics.error()
                alert = ScreenAlert(title: "Couldn't Save the Order", message: error.userMessage)
                await load() // nothing was saved, so show the server's order again
            }
        }
    }
}
