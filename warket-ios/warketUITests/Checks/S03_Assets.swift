//
//  S03_Assets.swift
//
//  Los activos: crear, editar, borrar, ordenar, buscar, filtrar, y sus notas y enlaces en el editor.
//

import XCTest

final class S03_Assets: SandboxCase {
    private func newAsset(in list: String) throws {
        try openList(list)
        try tap(app.buttons[t("New Asset")].firstMatch, "New Asset")
        try need(field("asset.name"), "the new asset's name")
    }

    /// VoiceOver doesn't get the icons, so neither does the robot: it looks at the colours of two
    /// corners of the place, where the link symbol of a missing one doesn't reach.
    private func checkIcon(_ id: String, beside title: String) throws {
        let name = app.staticTexts[title].firstMatch
        try reveal(name, "the link «\(title)»")
        let words = try settled(name, "the link «\(title)»")
        // The address goes under the title, and the icon is halfway between the two.
        let address = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "https://")).allElementsBoundByIndex
            .map(\.frame).filter { $0.minY >= words.maxY - 1 }.min { $0.minY < $1.minY } ?? words
        let icon = CGRect(x: words.minX - 32, y: (words.minY + address.maxY) / 2 - 10, width: 20, height: 20)
        var apart: [Int] = []
        let shows = time(upTo: 4) {
            let picture = picture()
            let paper = picture.color(at: CGPoint(x: words.minX - 6, y: icon.midY))
            apart = [0.15, 0.85].map { difference(paper, picture.color(at: CGPoint(x: icon.minX + 20 * $0, y: icon.minY + 20 * $0))) }
            return apart.allSatisfy { $0 > 60 }
        }
        check(id, "«\(title)» has the icon of its site beside it", shows != nil, "its corners against the row: \(apart)")
    }

    func test1_create() throws {
        covers("C3.1", "C3.2", "C3.4", "C3.6", "C3.7", "C3.8", "C3.18", "C3.20")
        try open()
        try waitForLists()
        try openList("Empty one")
        check("C3.1", "An empty list says so", sees(t("No Assets Yet"), within: 5) && sees(t("Tap + to add your first asset.")))
        try tap(app.buttons[t("New Asset")].firstMatch, "New Asset")
        try write("Sony", in: "asset.name")
        try write("sony", in: "asset.ticker")
        try write("Games and cameras", in: "asset.summary")
        snap("C3.18", "editor-top")

        try tap(app.buttons["Preview"].firstMatch, "Preview")
        check("C3.6", "With no notes the preview says so", sees(t("Nothing to preview"), within: 3))
        try tap(app.buttons["Write"].firstMatch, "Write")
        try write("# Plan", in: "asset.notes")
        try tap(app.buttons["Preview"].firstMatch, "Preview")
        check("C3.6", "The preview shows a title and not its «#»", app.staticTexts["Plan"].firstMatch.waitForExistence(timeout: 3) && !app.staticTexts["# Plan"].exists)
        try write("Japan", in: "tag.draft")
        try write("https://images.example.com/sony.png", in: "asset.image")
        snap("C3.18", "editor-middle")

        let links = [("news.example.com/markets", "Markets & coffee"), ("https://app.example.com", "A page made of scripts")]
        for (address, title) in links {
            try reveal(app.buttons[t("Add Resource")].firstMatch, "Add Resource").tap()
            try write("hello", in: "resource.url")
            check("C3.8", "«hello» can't be added", !sheetButton(t("Add")).isEnabled)
            try rewrite("tel:123", in: "resource.url")
            check("C3.8", "«tel:123» can't be added", !sheetButton(t("Add")).isEnabled)
            try rewrite(address, in: "resource.url")
            try tap(app.buttons[t("Fetch Title")].firstMatch, "Fetch Title")
            let brought = time(upTo: 6) { field("resource.title").value as? String == title }
            check("C3.7", "It brings «\(title)»", brought != nil, field("resource.title").value as? String ?? "")
            snap("C3.18", "add-resource")
            sheetButton(t("Add")).tap()
            _ = time(upTo: 4) { !field("resource.url").exists }
        }
        for (_, title) in links { try checkIcon("C3.20", beside: title) }
        snap("C3.18", "editor-end")
        note("C3.18", "The editor looks right", .review, "Look at the pictures")
        try save()
        let saved = try now(until: { $0.world.asset("Sony") != nil }).world.asset("Sony")
        check("C3.2", "Name, summary, notes, tag and image are saved",
              saved?.summary == "Games and cameras" && saved?.notes == "# Plan" && saved?.tags == ["japan"] && saved?.image == "https://images.example.com/sony.png",
              "\(saved.map { "\($0)" } ?? "nothing")")
        check("C3.2", "… and its two links", saved?.links == ["Markets & coffee|https://news.example.com/markets", "A page made of scripts|https://app.example.com"], saved?.links.joined(separator: ", ") ?? "")
        check("C3.2", "… and it's on screen", assetRow("Sony").waitForExistence(timeout: 5))
        check("C3.4", "The ticker is saved in capitals", saved?.ticker == "SONY", saved?.ticker ?? "")
    }

    func test2_onlyNameAndLongSummary() throws {
        covers("C3.3", "C3.5")
        try open()
        try waitForLists()
        try newAsset(in: "Empty one")
        check("C3.3", "Without a name it can't be saved", !sheetButton(t("Save")).isEnabled)
        try write("   ", in: "asset.name")
        check("C3.3", "… nor with spaces only", !sheetButton(t("Save")).isEnabled)
        try write("Alone", in: "asset.name")
        try save()
        let alone = try now(until: { $0.world.asset("Alone") != nil }).world.asset("Alone")
        check("C3.3", "Only with a name it's saved", alone != nil && alone?.ticker == "" && alone?.links.isEmpty == true)

        try need(assetRow("Alone"), "the new asset")
        try tap(app.buttons[t("New Asset")].firstMatch, "New Asset")
        try write("Long", in: "asset.name")
        try write(String(repeating: "abcde fghi", count: 26), in: "asset.summary")
        check("C3.5", "The counter stops at 250", sees("250/250", within: 5))
        try save()
        let long = try now(until: { $0.world.asset("Long") != nil }).world.asset("Long")
        check("C3.5", "250 characters are saved, or 249 if the last one is a space", (249...250).contains(long?.summary.count ?? 0), "\(long?.summary.count ?? 0)")
    }

    func test3_editFromPage() throws {
        covers("C3.9", "C3.10", "C3.17")
        try open()
        try waitForLists()
        try openAsset("Apple", in: "Long-term")
        rest(1)
        snap("C3.17", "page-top")
        try drag(from: CGPoint(x: 0.5, y: 0.8), to: CGPoint(x: 0.5, y: 0.25))
        rest(0.5)
        snap("C3.17", "page-middle")
        try drag(from: CGPoint(x: 0.5, y: 0.8), to: CGPoint(x: 0.5, y: 0.2))
        rest(0.5)
        snap("C3.17", "page-end")
        note("C3.17", "The whole page looks right", .review, "Look at the pictures")

        try more(t("Edit"))
        try rewrite("Apple Inc", in: "asset.name")
        // The links are the last thing of the editor. The page behind has the same words.
        try reveal(app.buttons[t("Add Resource")].firstMatch, "Add Resource")
        guard let link = find("Investor relations") else { throw lost("The first link isn't in the editor") }
        try settled(link, "the first link")
        let start = link.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5))
        start.press(forDuration: 0.05, thenDragTo: start.withOffset(CGVector(dx: -140, dy: 0)), withVelocity: 500, thenHoldForDuration: 0.2)
        try confirm("Delete")
        try save()
        let after = try now(until: { $0.world.asset("Apple Inc") != nil }).world.asset("Apple Inc")
        check("C3.9", "The link is gone and the other two aren't", after?.links.count == 2 && after?.links.contains { $0.hasPrefix("Investor") } == false, after?.links.joined(separator: ", ") ?? "")
        check("C3.10", "The rest stays as it was", after?.ticker == "AAPL" && after?.tags == ["tech", "us"])
        check("C3.10", "The page shows the new name", app.navigationBars["Apple Inc"].waitForExistence(timeout: 5))
        try goBack()
        check("C3.10", "… and so does the list", assetRow("Apple Inc").waitForExistence(timeout: 5))
    }

    func test4_delete() throws {
        covers("C3.11", "C3.12")
        try open()
        try waitForLists()
        try openList("Long-term")
        try swipeAction(t("Delete"), on: assetRow("Microsoft"), "Microsoft")
        check("C3.11", "It asks before", app.buttons[t("Delete Asset")].firstMatch.waitForExistence(timeout: 4))
        rest(0.5)
        let (isNear, gap) = isBeside(app.buttons[t("Delete Asset")].firstMatch, assetRow("Microsoft"))
        check("C3.11", "It points at the asset it would delete", isNear, gap)
        try cancelQuestion(with: t("Delete Asset"))
        check("C3.11", "With Cancel it's still there", try now().world.asset("Microsoft") != nil && assetRow("Microsoft").waitForExistence(timeout: 3))
        try swipeAction(t("Delete"), on: assetRow("Microsoft"), "Microsoft")
        try confirm(t("Delete Asset"))
        check("C3.11", "With yes it's gone", try now(until: { $0.world.asset("Microsoft") == nil }).world.asset("Microsoft") == nil)
        check("C3.11", "… also from the screen", time(upTo: 5) { !assetRow("Microsoft").exists } != nil)

        try tap(assetRow("Nestlé"), "Nestlé")
        try need(app.navigationBars["Nestlé"].firstMatch, "the page of Nestlé")
        try more(t("Delete"))
        try confirm(t("Delete Asset"))
        let after = try now(until: { $0.world.asset("Nestlé") == nil })
        check("C3.12", "Deleted from its page", after.world.asset("Nestlé") == nil && after.world.list("Long-term")?.assets.count == 2)
        check("C3.12", "… it goes back to the list, without it", app.navigationBars["Long-term"].waitForExistence(timeout: 5) && time(upTo: 5) { !assetRow("Nestlé").exists } != nil)
    }

    func test5_order() throws {
        covers("C3.13")
        try open()
        try waitForLists()
        try openList("Long-term")
        try tap(app.navigationBars.buttons["Edit"].firstMatch, "Edit")
        try move("Microsoft", over: "Apple")
        let names = try now(until: { $0.world.list("Long-term")?.assets.first?.name == "Microsoft" }).world.list("Long-term")?.assets.map(\.name) ?? []
        check("C3.13", "The new order is saved", Array(names.prefix(2)) == ["Microsoft", "Apple"], names.joined(separator: ", "))
    }

    func test6_searchAndFilter() throws {
        covers("C3.14", "C3.15")
        try open()
        try waitForLists()
        try openList("Long-term")
        try filter(by: "#tech")
        check("C3.15", "Only the ones with that tag", time(upTo: 4) { (try? rows("assets.row").count) == 2 } != nil, try rows("assets.row").joined(separator: " | "))
        try filter(by: t("All Tags"))
        for (text, name) in [("nestl", "Nestlé"), ("aapl", "Apple"), ("cloud", "Microsoft")] {
            try search(text)
            let shown = try rows("assets.row")
            check("C3.14", "«\(text)» finds \(name)", shown.count == 1 && shown[0].contains(name), shown.joined(separator: " | "))
        }
    }

    func test7_unsaved() throws {
        covers("C3.16", "C3.19")
        try open()
        try waitForLists()
        try openList("Long-term")
        try checkUnsaved("C3.16", asking: "C3.19", "New Asset", in: "asset.name") { try tap(app.buttons[t("New Asset")].firstMatch, "New Asset") }
        try tap(assetRow("Apple"), "Apple")
        try need(app.navigationBars["Apple"].firstMatch, "the page of Apple")
        try checkUnsaved("C3.16", asking: "C3.19", "Edit Asset", in: "asset.name") { try more(t("Edit")) }
        let after = try now().world.list("Long-term")?.assets.map(\.name) ?? []
        check("C3.19", "What was discarded isn't saved", after.count == 4 && after.contains("Apple"), after.joined(separator: ", "))
    }
}
