//
//  S02_Lists.swift
//
//  Las listas: crear, editar, borrar, ordenar, buscar, filtrar y las dos vistas.
//

import XCTest

final class S02_Lists: SandboxCase {
    func test1_create() throws {
        covers("C2.1", "C2.2", "C2.3", "C2.4", "C2.5")
        try open(startOver: "empty")
        try waitForLists()
        check("C2.1", "An empty vault says so", sees(t("No Lists Yet"), within: 5) && sees(t("Tap + to create your first list.")))
        snap("C2.17", "empty")

        try tap(app.buttons[t("New List")].firstMatch, "New List")
        try need(field("list.name"), "the new list's name")
        check("C2.3", "Without a name it can't be saved", !sheetButton(t("Save")).isEnabled)
        try write("First list", in: "list.name")
        check("C2.3", "With one it can", time(upTo: 3) { sheetButton(t("Save")).isEnabled } != nil)
        try write("Growth", in: "tag.draft")
        try tap(field("tag.add"), "Add")
        try write("growth", in: "tag.draft")
        try tap(field("tag.add"), "Add")
        try write("wrong", in: "tag.draft")
        try tap(field("tag.add"), "Add")
        try tap("Remove wrong")
        try write("Typed", in: "tag.draft")
        snap("C2.17", "new-list")
        let before = try now()
        try save()
        let after = try now(until: { $0.world.lists.count == 1 })
        check("C2.2", "The list is saved", after.world.names == ["First list"], after.world.names.joined(separator: ", "))
        check("C2.2", "… and it's on screen", listRow("First list").waitForExistence(timeout: 5))
        check("C2.2", "… and it vibrates", after.senses.felt(since: before.senses).contains("success"))
        let tags = after.world.lists.first?.tags ?? []
        check("C2.4", "The tag nobody pressed Add for is saved", tags.contains("typed"), tags.joined(separator: ", "))
        check("C2.5", "Tags in small letters, once each, without the one taken out", tags == ["growth", "typed"], tags.joined(separator: ", "))

        try tap(app.buttons[t("New List")].firstMatch, "New List")
        try write("Second list", in: "list.name")
        try save()
        let last = try now(until: { $0.world.lists.count == 2 })
        check("C2.2", "The next one goes last", last.world.names == ["First list", "Second list"], last.world.names.joined(separator: ", "))
    }

    func test2_editAndDelete() throws {
        covers("C2.6", "C2.7", "C2.8")
        try open()
        try waitForLists()
        try swipeAction(t("Edit"), on: listRow("Crypto"), "the list Crypto")
        try rewrite("Coins", in: "list.name")
        try save()
        let edited = try now(until: { $0.world.list("Coins") != nil })
        check("C2.6", "The new name is saved, with the same tags and assets", edited.world.list("Coins")?.tags == ["crypto", "risky"] && edited.world.list("Coins")?.assets.count == 2)
        check("C2.6", "… and it's on screen", listRow("Coins").waitForExistence(timeout: 5))

        try swipeAction(t("Delete"), on: listRow("Coins"), "the list Coins")
        check("C2.7", "It asks, and says how many assets go", app.buttons["Delete List & 2 Assets"].firstMatch.waitForExistence(timeout: 4))
        rest(0.5)
        let (isNear, gap) = isBeside(app.buttons["Delete List & 2 Assets"].firstMatch, listRow("Coins"))
        check("C2.7", "It points at the list it would delete", isNear, gap)
        snap("C2.17", "delete-question")
        try cancelQuestion(with: "Delete List & 2 Assets")
        check("C2.7", "With Cancel it's still there", try now().world.list("Coins") != nil && listRow("Coins").waitForExistence(timeout: 3))

        try swipeAction(t("Delete"), on: listRow("Coins"), "the list Coins")
        try confirm("Delete List & 2 Assets")
        let after = try now(until: { $0.world.lists.count == 5 })
        check("C2.8", "The list and its assets are gone", after.world.list("Coins") == nil && after.world.asset("Bitcoin") == nil)
        check("C2.8", "… also from the screen", time(upTo: 5) { !listRow("Coins").exists } != nil)
        check("C2.8", "… and the others are all there", after.world.lists.count == 5, "\(after.world.lists.count)")
    }

    func test3_order() throws {
        covers("C2.9")
        try open()
        try waitForLists()
        try tap(app.navigationBars.buttons["Edit"].firstMatch, "Edit")
        try move("Crypto", over: "Long-term")
        let after = try now(until: { $0.world.names.first == "Crypto" })
        check("C2.9", "The new order is saved", Array(after.world.names.prefix(2)) == ["Crypto", "Long-term"], after.world.names.prefix(3).joined(separator: ", "))
        check("C2.9", "… and it vibrates once", after.senses.felt.filter { $0 == "light" }.count == 1, after.senses.felt.joined(separator: ", "))
        try open(startOver: nil)
        try waitForLists()
        let shown = try rows("lists.row")
        check("C2.9", "Closed and opened again, it's the same", shown.first?.contains("Crypto") == true, shown.first ?? "no rows")
    }

    func test4_grid() throws {
        covers("C2.10", "C2.11", "C2.17")
        try open()
        try waitForLists()
        snap("C2.17", "list")
        try more(t("Grid"))
        check("C2.10", "It turns into a grid", app.buttons["lists.card"].firstMatch.waitForExistence(timeout: 4))
        rest(0.8)
        snap("C2.17", "grid")
        note("C2.17", "The list and the grid look right", .review, "Look at the pictures")
        try open(startOver: nil)
        try waitForLists()
        check("C2.10", "Closed and opened again, it's still a grid", app.buttons["lists.card"].firstMatch.waitForExistence(timeout: 4))

        row("lists.card", "Crypto").press(forDuration: 1.2)
        check("C2.11", "Holding a tile offers Edit and Delete", app.buttons[t("Edit")].firstMatch.waitForExistence(timeout: 4) && app.buttons[t("Delete")].exists)
        try confirm(t("Edit"))
        try rewrite("Coins", in: "list.name")
        try save()
        check("C2.11", "It can be edited from there", try now(until: { $0.world.list("Coins") != nil }).world.list("Coins") != nil)
        let tile = try need(row("lists.card", "Coins"), "the tile Coins")
        try settled(tile, "the tile Coins")
        tile.press(forDuration: 1.2)
        try confirm(t("Delete"))
        let question = try need(app.buttons["Delete List & 2 Assets"].firstMatch, "the question")
        rest(0.5)
        let (isNear, gap) = isBeside(question, row("lists.card", "Coins"))
        check("C2.11", "The question points at its tile", isNear, gap)
        snap("C2.17", "delete-question-grid")
        try confirm("Delete List & 2 Assets")
        check("C2.11", "… and deleted", try now(until: { $0.world.list("Coins") == nil }).world.list("Coins") == nil)
    }

    func test5_counts() throws {
        covers("C2.12")
        try open()
        try waitForLists()
        let world = try now().world
        for list in world.lists where !list.assets.isEmpty {
            let count = list.assets.count
            let label = try reveal(listRow(list.name), list.name).label
            check("C2.12", "«\(list.name.prefix(20))» says \(count)", label.contains("\(count) \(count == 1 ? "asset" : "assets")"), label)
        }
        try drag(from: CGPoint(x: 0.5, y: 0.3), to: CGPoint(x: 0.5, y: 0.8))
        try openList("Crypto")
        try tap(app.buttons[t("New Asset")].firstMatch, "New Asset")
        try write("Solana", in: "asset.name")
        try save()
        try need(assetRow("Solana"), "the new asset")
        try goBack()
        try waitForLists()
        check("C2.12", "Back from adding one, it says 3", time(upTo: 5) { listRow("Crypto").label.contains("3 assets") } != nil, listRow("Crypto").label)
    }

    func test7_comingBack() throws {
        covers("C2.16")
        try open(away: "newList")
        try waitForLists()
        try leaveAndComeBack()
        check("C2.16", "What was added from the web shows by itself", listRow("From the web").waitForExistence(timeout: 6))
        let before = try now().world.reads
        try drag(from: CGPoint(x: 0.5, y: 0.25), to: CGPoint(x: 0.5, y: 0.8), speed: 700, hold: 0.8)
        check("C2.16", "Pulling down brings no wheel and asks nothing", try !app.activityIndicators.firstMatch.exists && now().world.reads == before)

        try open(away: "offline")
        try waitForLists()
        try leaveAndComeBack()
        rest(1.5)
        check("C2.16", "Back without connection, the lists stay", listRow("Long-term").exists && !sees(t("Couldn't Load Lists")))
    }

    func test6_searchAndFilter() throws {
        covers("C2.13", "C2.14", "C2.15", "C2.19")
        /// Above the lines of its icon.
        func filterColor() throws -> [Int] {
            let frame = try settled(app.navigationBars.buttons[t("Filter")].firstMatch, "the filter")
            return picture().color(at: CGPoint(x: frame.midX, y: frame.minY + frame.height * 0.2))
        }
        try open()
        try waitForLists()
        var plain = try filterColor()
        try filter(by: "#risky")
        check("C2.14", "Only the lists with that tag", time(upTo: 4) { (try? rows("lists.row").count) == 2 } != nil, try rows("lists.row").joined(separator: " | "))
        rest(0.6) // the menu goes
        var active = try filterColor()
        check("C2.19", "A filter shows on its button", difference(plain, active) > 60, "\(plain) → \(active)")
        snap("C2.17", "filtered")
        try filter(by: t("All Tags"))
        check("C2.14", "All Tags brings them back", time(upTo: 4) { listRow("Long-term").exists } != nil)

        for (text, list) in [("divid", "Dividend"), ("nestl", "Long-term"), ("eth", "Crypto")] {
            try search(text)
            let shown = try rows("lists.row")
            check("C2.13", "«\(text)» finds \(list)", shown.count == 1 && shown[0].contains(list), shown.joined(separator: " | "))
        }
        try search("zzz")
        check("C2.15", "With no results it says so", sees(t("No Matches"), within: 3))
        snap("C2.17", "no-matches")
        try tap(t("Show All"))
        check("C2.15", "Show All brings everything back", listRow("Long-term").waitForExistence(timeout: 4))

        try open()
        try waitForLists()
        try openList("Long-term")
        plain = try filterColor()
        try filter(by: "#tech")
        rest(0.6)
        active = try filterColor()
        check("C2.19", "… in the assets too", difference(plain, active) > 60, "\(plain) → \(active)")
        snap("C2.17", "filtered-assets")
    }

    func test8_unsaved() throws {
        covers("C2.18", "C2.20")
        try open()
        try waitForLists()
        try checkUnsaved("C2.18", asking: "C2.20", "New List", in: "list.name") { try tap(app.buttons[t("New List")].firstMatch, "New List") }
        try checkUnsaved("C2.18", asking: "C2.20", "Edit List", in: "list.name") { try swipeAction(t("Edit"), on: listRow("Crypto"), "the list Crypto") }
        let after = try now().world.lists.map(\.name)
        check("C2.20", "What was discarded isn't saved", after.count == 6 && after.contains("Crypto"), after.joined(separator: ", "))
    }
}
