//
//  S09_Looks.swift
//
//  Fotos de cada pantalla en claro, en oscuro y con el texto grande, y los nombres para VoiceOver.
//

import XCTest

final class S09_Looks: SandboxCase {
    // One test per look: if one stops, the others don't.
    func test1_light() throws { covers("C9.1"); try walk("C9.1", .light) }
    func test2_dark() throws { covers("C9.2"); try walk("C9.2", .dark) }
    func test3_largeText() throws { covers("C9.3"); try walk("C9.3", .largeText) }
    func test4_largestText() throws { covers("C9.4"); try walk("C9.4", .largestText) }

    private func walk(_ id: String, _ look: Look) throws {
        try open(startOver: "first", look: look)
        try waitForUnlock()
        rest(0.6)
        try self.look(id, at: "unlock", look)
        try tap(t("Generate New Phrase"))
        rest(0.6)
        if look.textSize == nil {
            try self.look(id, at: "phrase", look)
        } else {
            // The words can fill the screen: a finger on them has to move the page down to the switch.
            // Only the picture here. `look` ends with iOS's own search for cut texts, which changes the
            // size of the text for a moment, and after it the field keeps the finger's push for itself.
            snap(id, "\(look.name)-phrase")
            let saved = try reveal(app.switches[t("I saved my 12 words")].firstMatch, "the switch of the 12 words")
            // Under the bar of «Access Vault» it can be touched, but not seen.
            let bar = app.buttons[t("Access Vault")].firstMatch
            for _ in 0..<6 where saved.frame.maxY > bar.frame.minY {
                try drag(from: CGPoint(x: 0.5, y: 0.6), to: CGPoint(x: 0.5, y: 0.4), speed: 300, hold: 0.3)
            }
            rest(0.4)
            try self.look(id, at: "phrase-2", look)
        }

        try open(look: look)
        try waitForLists()
        try need(listRow("Long-term"), "the lists")
        rest(0.5)
        try self.look(id, at: "lists", look)
        try tap(app.buttons[t("New List")].firstMatch, "New List")
        try need(field("list.name"), "the new list")
        rest(0.8)
        try self.look(id, at: "new-list", look)
        try closeSheet()
        _ = time(upTo: 4) { !field("list.name").exists }

        try openAsset("Apple", in: "Long-term")
        rest(0.8)
        try self.look(id, at: "asset", look)
        for part in ["asset-2", "asset-3"] {
            try drag(from: CGPoint(x: 0.5, y: 0.8), to: CGPoint(x: 0.5, y: 0.2))
            rest(0.4)
            try self.look(id, at: part, look)
        }
        if look.textSize != nil {
            // With big text they're further down.
            try reveal(app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Call the broker")).firstMatch, "the last link")
            rest(0.4)
            try self.look(id, at: "links", look)
        }
        try more(t("Edit"))
        try need(field("asset.name"), "the editor")
        rest(0.8)
        try self.look(id, at: "editor", look)
        try closeSheet()
        _ = time(upTo: 4) { !field("asset.name").exists }
        try goBack()
        try need(app.navigationBars["Long-term"].firstMatch, "the list")
        rest(0.6)
        try self.look(id, at: "assets", look)
        try goBack()
        try waitForLists()
        try more(t("Grid"))
        rest(0.8)
        try self.look(id, at: "grid", look)
        note(id, "Everything can be read (\(look.name))", .review, "Look at the pictures")
    }

    func test5_names() throws {
        covers("C9.5")
        func named(_ place: String) throws {
            let nameless = try nameless(), buttons = try screen().filter { $0.type == .button }.count
            check("C9.5", "\(place): every button has a name", buttons > 0 && nameless.isEmpty, "\(buttons) buttons, \(nameless.count) without a name")
        }
        try open(startOver: "first")
        try waitForUnlock()
        try named("The first screen")
        try open()
        try waitForLists()
        try named("Lists")
        try openAsset("Apple", in: "Long-term")
        try named("An asset")
        try more(t("Edit"))
        try need(field("asset.name"), "the editor")
        rest(0.6)
        try named("The editor")
    }

    func test6_loadingLight() throws { covers("C9.6"); try loading(.light) }
    func test7_loadingDark() throws { covers("C9.6"); try loading(.dark) }

    /// Each one while it loads and once it has, to compare them.
    private func loading(_ look: Look) throws {
        func pair(_ screen: String, _ arrives: XCUIElement) throws {
            try need(skeleton, "the grey shapes of \(screen)", within: 3)
            rest(0.6)
            snap("C9.6", "\(look.name)-\(screen)-1-loading")
            try need(arrives, screen, within: 12)
            rest(0.6)
            snap("C9.6", "\(look.name)-\(screen)-2-loaded")
        }
        try open(look: look, isSlow: true)
        try pair("lists", listRow("Long-term"))
        listRow("Long-term").tap()
        try pair("assets", assetRow("Apple"))
        try goBack()
        try more(t("Grid"))
        try open(startOver: nil, look: look, isSlow: true)
        try pair("grid", row("lists.card", "Long-term"))
        note("C9.6", "The grey shapes look like what comes (\(look.name))", .review, "Look at the pictures")
    }
}
