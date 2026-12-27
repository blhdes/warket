import Foundation
import SwiftUI
import UIKit

/// The app's own calls against the invented server, without a screen: that it answers like
/// `server/API.md` says, so what the robot finds on the iPhone is the app's and not the server's.
@main
struct MacChecks {
    @MainActor
    static func main() async {
        do { try await all() } catch { check("Nothing stops halfway", false, "\(error)") }
    }

    @MainActor
    static func all() async throws {
        try FileManager.default.createDirectory(at: .applicationSupportDirectory, withIntermediateDirectories: true)
        SandboxWorld.start(from: "normal", isSlow: false, orders: [:])
        let session = Session()
        guard let access = session.access else { return check("«normal» is signed in", false) }
        check("«normal» is signed in", !access.isReadOnly)
        let mine = VaultRepository(access: access)

        var lists = try await mine.fetchLists()
        check("Six lists, with their counts", lists.map(\.assetCount) == [4, 2, 1, 0, 40, 1], "\(lists.map(\.assetCount))")
        let made = try await mine.createList(name: " New ", tags: ["A", "a", " b "])
        check("A new list is tidied, and goes last", made.name == "New" && made.tags == ["a", "b"] && made.position == 6)
        try await mine.reorderLists(ids: [made.id] + lists.map(\.list.id))
        lists = try await mine.fetchLists()
        check("The order is saved", lists.first?.list.id == made.id && lists.count == 7)
        check("An order with one missing is refused", await status { try await mine.reorderLists(ids: [made.id]) } == 400)

        let asset = try await mine.addAsset(listId: made.id, name: "One", ticker: "one", summary: "", description: "", tags: [], resources: [], imageUrl: "https://a.example.com/x.png")
        check("The ticker in capitals", asset.ticker == "ONE" && asset.imageUrl != nil)
        let changed = try await mine.updateAsset(id: asset.id, fields: AssetUpdate(summary: "Two", image_url: ""))
        check("Only what's sent changes, and an empty image goes", changed.name == "One" && changed.summary == "Two" && changed.imageUrl == nil)
        check("A summary too long is refused", await status { _ = try await mine.updateAsset(id: asset.id, fields: AssetUpdate(summary: String(repeating: "a", count: 251))) } == 400)

        let file = try await mine.exportVault()
        let added = try await mine.importVault(file)
        check("Its own file adds no lists, and every asset again", added.lists == 0 && added.assets == 49, "\(added)")
        try await mine.deleteList(id: made.id)
        let index = try await mine.fetchAssetIndex()
        check("A deleted list takes its assets", !index.contains { $0.listId == made.id })

        let key = try await mine.upsertShare()
        let theirs = VaultRepository(access: .shared(shareKey: key))
        try await theirs.checkAccess()
        check("A share key reads", try await theirs.fetchLists().count == 6)
        check("… and doesn't write", await status { try await theirs.createList(name: "No", tags: []) } == 403)
        check("One that nobody has is refused", await status { try await VaultRepository(access: .shared(shareKey: String(repeating: "ab", count: 32))).checkAccess() } == 404)

        try await mine.deleteVault()
        check("Deleted: nothing left, and the key stops working", try await mine.fetchLists().isEmpty)
        check("… for the others too", await status { try await theirs.checkAccess() } == 404)

        SandboxWorld.net = .readOnlyNet
        check("With no way to save it reads", try await mine.fetchLists().isEmpty)
        check("… and says why it can't save", await status { try await mine.createList(name: "No", tags: []) } == 0)
        SandboxWorld.net = .online

        check("The title of a page", await TitleFetcher.fetch("news.example.com") == "Markets & coffee")
        check("The title of one made of scripts", await TitleFetcher.fetch("https://app.example.com") == "A page made of scripts")
        check("None where there's no page", await TitleFetcher.fetch("https://nobody.example.com") == nil)

        func title(_ html: String) -> String? { TitleFetcher.extractTitle(from: "<html><head>\(html)</head></html>") }
        check("An apostrophe doesn't cut it", title(#"<meta property="og:title" content="Nestlé's best year">"#) == "Nestlé's best year")
        check("… nor inner quotes", title(#"<meta property='og:title' content='He said "buy"'>"#) == #"He said "buy""#)
        check("The text can go first", title(#"<meta content="It's first" property="og:title">"#) == "It's first")
        check("Twitter's, either way", title(#"<meta property="twitter:title" content="One">"#) == "One" && title(#"<meta name="twitter:title" content="Two">"#) == "Two")
        check("Another tag's text isn't taken", title(#"<meta property="og:site_name" content="Site"><meta property="og:title" content="Page">"#) == "Page")
        check("An empty one is passed over", title(#"<meta property="og:title" content=""><title>Real</title>"#) == "Real")
        check("Symbols, spaces and lines", title("<title>\n  A &amp; B &#8211;  C\n</title>") == "A & B – C")
        check("A bare site name isn't useful", await TitleFetcher.fetch("https://forum.example.com/d") == nil)
        check("… but on its front page it is", await TitleFetcher.fetch("https://forum.example.com") == "Forum")
        check("A wall for robots isn't", await TitleFetcher.fetch("https://wall.example.com/e") == nil)
        check("Nor one with codes left in it", !TitleFetcher.isUseful("Caf&eacute;", for: URL(filePath: "/")) && TitleFetcher.isUseful("AT&T rises; bonds fall", for: URL(filePath: "/")))
        check("A drawing's title isn't the page's", TitleFetcher.extractTitle(from: "<html><head></head><body><svg><title>Menu</title></svg></body></html>") == nil)
        check("A very long one is cut", title("<title>\(String(repeating: "a", count: 900))</title>")?.count == 200)
        check("A post from X: who and what, without its links", await TitleFetcher.fetch("https://x.com/ana/status/1") == "Ana on X: Buying #gold & waiting Not advice")
        for link in ["https://www.reddit.com/r/a/comments/1/", "https://redd.it/1"] {
            check("One from Reddit: \(link)", await TitleFetcher.fetch(link) == "Is it too late to buy?")
        }
        for link in ["https://x.com/ana", "https://www.reddit.com/r/a/"] {
            check("Their other pages don't say enough: \(link)", await TitleFetcher.fetch(link) == nil)
        }
        for (paper, name) in ["2026": "Acme annual report 2026", "Q4%20letter": "Q4 letter.pdf"] {
            let found = await TitleFetcher.fetch("https://papers.example.com/\(paper).pdf")
            check("A PDF, by its title or its file: \(name)", found == name, found ?? "nothing")
        }
        let start = Date()
        check("It gives up in time", await TitleFetcher.fetch("https://news.example.com", within: 0.05) == nil && Date().timeIntervalSince(start) < 0.14)

        check("A tag nobody pressed Add for", TagEditor.adding(" Gold ", to: ["a"]) == ["a", "gold"] && TagEditor.adding("A", to: ["a"]) == ["a"] && TagEditor.adding("  ", to: []) == [])

        notes()
        try await store()

        // A toolbar ignores some styles on its menus, and nothing warns about it.
        let styles = [nil, "gold"].map { toolbarStyle(TagFilterMenu(tags: ["gold"], selection: .constant($0))) }
        check("With a tag, the filter button stands out", styles == [.plain, .prominent], "\(styles.map { $0?.rawValue ?? -1 })")

        // The Keychain and the settings, launch by launch.
        session.signOut()
        check("Locked, the next launch asks for the words", Session().access == nil)
        UserDefaults.standard.set(true, forKey: "warket.remember")
        UserDefaults.standard.set(SandboxWorld.hash(SandboxWorld.phrase), forKey: "warket.vault_hash")
        check("An older version's key opens the vault", Session().access != nil)
        check("… and leaves the settings", UserDefaults.standard.string(forKey: "warket.vault_hash") == nil && Session().access != nil)
        UserDefaults.standard.set(false, forKey: "warket.remember")
        check("A key left by a deleted app opens nothing", Session().access == nil && !SandboxWorld.report.hasSavedKey)
    }

    /// The words the app makes, and the vault of the App Store screenshots.
    @MainActor
    static func store() async throws {
        let words = Set(Wordlist.words)
        check("The words don't repeat, and there are plenty", words.count == Wordlist.words.count && words.count > 480, "\(words.count)")
        check("Two made phrases aren't the same", SeedPhrase.generate() != SeedPhrase.generate())

        SandboxWorld.start(from: "storeFirst", isSlow: false, orders: [:])
        let phrase = SeedPhrase.generate()
        check("The App Store's words are the app's own", phrase == SandboxStore.phrase && phrase.split(separator: " ").count == 12 && phrase.split(separator: " ").allSatisfy { words.contains(String($0)) })

        SandboxWorld.start(from: "store", isSlow: false, orders: [:])
        guard let access = Session().access else { return check("«store» is signed in", false) }
        let mine = VaultRepository(access: access), lists = try await mine.fetchLists()
        check("The App Store's vault: ten lists, with their counts", lists.map(\.assetCount) == [9, 12, 14, 5, 4, 11, 8, 9, 3, 7], "\(lists.map(\.assetCount))")
        let core = try await mine.fetchAssets(listId: lists[0].list.id)
        check("… every summary fits", core.allSatisfy { !$0.summary.isEmpty && $0.summary.count <= Asset.summaryLimit })
        check("… its notes can be edited with their format", core.filter { !$0.description.isEmpty }.map { NoteFormat.canEdit($0.description) } == [true, true])
        let links = core.flatMap(\.resources)
        check("… and its links open", links.count == 8 && links.allSatisfy { URL(string: $0.url)?.isWebLink == true && !$0.title.isEmpty && !$0.favicon.isEmpty })
        SandboxWorld.start(from: "normal", isSlow: false, orders: [:])
    }

    /// What becomes of a button in a toolbar, without showing it.
    @MainActor
    static func toolbarStyle(_ item: some View) -> UIBarButtonItem.Style? {
        let host = UIHostingController(rootView: NavigationStack { Text("a").toolbar { ToolbarItem(placement: .topBarTrailing) { item } } })
        host.view.frame = CGRect(x: 0, y: 0, width: 390, height: 844)
        host.beginAppearanceTransition(true, animated: false)
        for _ in 0..<8 {
            host.view.setNeedsLayout()
            host.view.layoutIfNeeded()
            host._render(seconds: 0) // without a window it doesn't by itself
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.04))
        }
        host.endAppearanceTransition()
        func all(_ one: UIViewController) -> [UIViewController] { [one] + one.children.flatMap(all) }
        return all(host).flatMap { $0.navigationItem.trailingItemGroups.flatMap(\.barButtonItems) }.first?.style
    }

    static func status(_ call: () async throws -> Void) async -> Int? {
        do { try await call(); return nil } catch { return (error as? APIError)?.status }
    }

    static func check(_ title: String, _ passed: Bool, _ note: String = "") {
        print("\(passed ? "✅" : "❌") \(title)\(note.isEmpty ? "" : " · \(note)")")
    }
}
