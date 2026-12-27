//
//  StoreShots.swift
//
//  The App Store screenshots. It isn't in Checks/ because it answers no box of the
//  list: scripts/device-test/device-test.sh shots runs it, and leaves them in
//  store/screenshots/raw/<language>/<shot>.png.
//
//  What shows is one invented vault, months of research: warket/Sandbox/SandboxStore.swift.
//  Their order and captions are chosen later, with the pictures: store/RELEASE.md, phase 4.
//

import XCTest

final class StoreShots: SandboxCase {
    func test_en_US() throws { try shoot("en-US", language: "en") }

    private func shoot(_ locale: String, language: String) throws {
        /// Opens the app, goes to the screen, and keeps it once everything has loaded.
        func shot(
            _ name: String, from recipe: String = "store", isDark: Bool = false, settings: [String: String] = [:],
            wait: TimeInterval = 2, _ goThere: () throws -> Void
        ) throws {
            try open(startOver: recipe, look: Look(name: locale, language: language, isDark: isDark), settings: settings)
            try goThere()
            rest(wait)
            try stayInFront()
            snap("shot__\(locale)", name)
        }
        /// Moves the page up by a part of the screen, and leaves it still.
        func pull(_ part: CGFloat) throws {
            try drag(from: CGPoint(x: 0.5, y: 0.8), to: CGPoint(x: 0.5, y: 0.8 - part), speed: 300, hold: 0.5)
        }

        for (name, isDark) in [("lists", false), ("lists-dark", true)] {
            try shot(name, isDark: isDark) {
                try waitForLists()
                try need(listRow("the core"), "the lists")
            }
        }
        try shot("core") {
            try waitForLists()
            try openList("the core")
            try need(assetRow("Gold"), "the core, with its assets")
        }

        // The same page three times: how it opens, its notes, and its links.
        func openGold() throws {
            try waitForLists()
            try openAsset("Gold", in: "the core")
            rest(1)
        }
        try shot("gold", openGold)
        try shot("gold-notes") {
            try openGold()
            try pull(0.35)
        }
        for (name, isDark) in [("links", false), ("links-dark", true)] {
            try shot(name, isDark: isDark) {
                try openGold()
                for _ in 0..<4 { try pull(0.6) }
                try need(app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "Gold - Wikipedia")).firstMatch, "the last link")
            }
        }

        try shot("words", from: "storeFirst", isDark: true) {
            try waitForUnlock()
            try tap(t("Generate New Phrase"))
            try need(app.switches[t("I saved my 12 words")].firstMatch, "the switch of the 12 words")
            try flip(t("I saved my 12 words"))
        }

        try shot("writing") {
            try waitForLists()
            try openAsset("World index fund", in: "the core")
            try more(t("Edit"))
            let notes = try reveal(field("asset.notes"), "the notes")
            try settled(notes, "the notes")
            step = "putting the cursor at the end of the notes"
            // The last line, to the right of its words.
            notes.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.93)).tap()
            try need(app.keyboards.firstMatch, "the keyboard")
            try need(app.buttons["notes.list"].firstMatch, "the bar of the notes")
        }

        try shot("grid", isDark: true, settings: ["warket.listsLayout": "grid"]) {
            try waitForLists()
            try need(row("lists.card", "the core"), "the grid")
        }
    }
}
