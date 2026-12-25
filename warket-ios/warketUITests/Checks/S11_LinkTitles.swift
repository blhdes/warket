//
//  S11_LinkTitles.swift
//
//  El título de los enlaces: que se guarden con el de su página y no con la dirección.
//

import XCTest

final class S11_LinkTitles: SandboxCase {
    private func openEditor(isSlow: Bool = false, orders: [String: String] = [:]) throws {
        try open(isSlow: isSlow, orders: orders)
        try waitForLists(within: 25)
        try openList("Empty one")
        try tap(app.buttons[t("New Asset")].firstMatch, "New Asset")
        try write("Links", in: "asset.name")
    }

    private func openLink(_ address: String) throws {
        try reveal(app.buttons[t("Add Resource")].firstMatch, "Add Resource").tap()
        try write(address, in: "resource.url")
    }

    /// Add, and wait for the sheet to go.
    private func add() throws {
        step = "adding the link"
        sheetButton(t("Add")).tap()
        guard time(upTo: 14, until: { !field("resource.url").exists }) != nil else { throw lost("The link was never added") }
    }

    private func savedLinks() throws -> [String] {
        try save()
        return try now(within: 10, until: { $0.world.asset("Links") != nil }).world.asset("Links")?.links ?? []
    }

    private func title(of links: [String], _ place: Int) -> String {
        links.indices.contains(place) ? String(links[place].split(separator: "|")[0]) : "nothing"
    }

    func test1_withoutTouchingAnything() throws {
        covers("C11.1", "C11.5", "C11.6", "C11.7", "C11.11")
        try openEditor()
        for address in ["https://news.example.com/a", "https://quotes.example.com/b", "https://nobody.example.com/c", "https://forum.example.com/d", "https://wall.example.com/e"] {
            try openLink(address)
            try add()
        }
        let links = try savedLinks()
        func name(_ place: Int) -> String { title(of: links, place) }
        check("C11.1", "The page's title, only with Add", name(0) == "Markets & coffee", name(0))
        check("C11.5", "The whole title, with its apostrophe", name(1) == "Nestlé's best year", name(1))
        check("C11.6", "Without a title, its address", name(2) == "https://nobody.example.com/c", name(2))
        check("C11.7", "The site's bare name isn't used", name(3) == "https://forum.example.com/d", name(3))
        check("C11.7", "… nor a wall for robots", name(4) == "https://wall.example.com/e", name(4))

        try tap(assetRow("Links"), "the asset")
        let row = try need(app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Markets & coffee")).firstMatch, "the link on its page")
        check("C11.11", "Its page shows the title, and the address under it", row.label.contains("https://news.example.com/a"), row.label)
        snap("C11.11", "page")
    }

    func test2_whileWriting() throws {
        covers("C11.2", "C11.3", "C11.4")
        try openEditor()
        try openLink("https://news.example.com/a")
        app.typeText("\n")
        check("C11.2", "Done brings the title", time(upTo: 5) { field("resource.title").value as? String == "Markets & coffee" } != nil, field("resource.title").value as? String ?? "")
        snap("C11.2", "filled")
        try rewrite("https://quotes.example.com/b", in: "resource.url")
        try add()

        try openLink("https://news.example.com/a")
        try write("My own name", in: "resource.title")
        rest(1)
        try add()
        let links = try savedLinks()
        check("C11.4", "Another address, another title", links.first == "Nestlé's best year|https://quotes.example.com/b", links.first ?? "nothing")
        check("C11.3", "A title written by hand stays", links.last == "My own name|https://news.example.com/a", links.last ?? "nothing")
    }

    func test3_slow() throws {
        covers("C11.8", "C11.9")
        try openEditor(isSlow: true)
        try openLink("https://quotes.example.com/b")
        sheetButton(t("Add")).tap()
        check("C11.8", "A grey line where the title goes, and no wheel", skeleton.waitForExistence(timeout: 1.5) && !app.activityIndicators.firstMatch.exists)
        snap("C11.8", "waiting")
        try closeSheet()
        rest(6) // longer than the page takes
        check("C11.9", "Closed while it waits, it adds nothing", !app.staticTexts["https://quotes.example.com/b"].exists)
        try openLink("https://news.example.com/a")
        try add()
        let links = try savedLinks()
        check("C11.8", "It waits for the title", links.last == "Markets & coffee|https://news.example.com/a", links.joined(separator: ", "))
        check("C11.9", "… and only the second one is saved", links.count == 1, "\(links.count)")
    }

    func test4_offline() throws {
        covers("C11.10")
        try open(away: "offlineAWhile")
        try waitForLists()
        try openList("Empty one")
        try tap(app.buttons[t("New Asset")].firstMatch, "New Asset")
        try write("Links", in: "asset.name")
        try reveal(app.buttons[t("Add Resource")].firstMatch, "Add Resource").tap()
        try write("https://news.example.com/a", in: "resource.url")
        try leaveAndComeBack()
        let isOffline = try now().world.net == "offline"
        sheetButton(t("Add")).tap()
        let wait = time(upTo: 9) { !field("resource.url").exists }
        check("C11.10", "Without connection it's added all the same", isOffline && wait != nil, "offline: \(isOffline)")
        try now(within: 20, until: { $0.world.net == "online" })
        let links = try savedLinks()
        check("C11.10", "… with its address", links == ["https://news.example.com/a|https://news.example.com/a"], links.joined(separator: ", "))
    }

    func test5_posts() throws {
        covers("C11.12", "C11.13", "C11.15")
        try openEditor()
        for address in ["https://x.com/ana/status/1", "https://redd.it/1", "https://app.example.com/a"] {
            try openLink(address)
            try add()
        }
        let links = try savedLinks()
        check("C11.12", "A post from X: who wrote it and what it says", title(of: links, 0) == "Ana on X: Buying #gold & waiting Not advice", title(of: links, 0))
        check("C11.12", "One from Reddit, by its short link", title(of: links, 1) == "Is it too late to buy?", title(of: links, 1))
        check("C11.12", "… which stays as it was written", links.indices.contains(1) && links[1].hasSuffix("|https://redd.it/1"), links.joined(separator: ", "))
        check("C11.13", "A page made of scripts, not its drawing", title(of: links, 2) == "A page made of scripts", title(of: links, 2))

        try tap(assetRow("Links"), "the asset")
        func height(_ words: String) throws -> CGFloat {
            try settled(app.buttons.matching(NSPredicate(format: "label CONTAINS %@", words)).firstMatch, "the link «\(words)»").height
        }
        let long = try height("Ana on X"), short = try height("Is it too late")
        check("C11.15", "A long title takes another line", long > short + 15, "\(Int(long)) and \(Int(short)) points")
        snap("C11.15", "long-title")
    }

    func test6_papers() throws {
        covers("C11.14")
        try openEditor()
        for address in ["https://papers.example.com/2026.pdf", "https://papers.example.com/Q4%20letter.pdf"] {
            try openLink(address)
            try add()
        }
        let links = try savedLinks()
        check("C11.14", "A PDF: the title it has inside", title(of: links, 0) == "Acme annual report 2026", title(of: links, 0))
        check("C11.14", "… or the name of the file, if it's not one", title(of: links, 1) == "Q4 letter.pdf", title(of: links, 1))
    }
}
