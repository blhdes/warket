//
//  Steps.swift
//
//  The ways in and out of each screen of warket.
//

import CryptoKit
import XCTest

extension SandboxCase {
    // MARK: - Where it is

    var phraseField: XCUIElement { app.descendants(matching: .any)["unlock.phrase"].firstMatch }

    func waitForUnlock() throws { try need(phraseField, "the first screen", within: 15) }

    /// The grey shapes of something that's loading.
    var skeleton: XCUIElement { app.descendants(matching: .any)["skeleton"].firstMatch }

    /// The lists, loaded.
    func waitForLists(within seconds: TimeInterval = 15) throws {
        step = "waiting for the lists"
        guard time(upTo: seconds, until: { app.navigationBars["Lists"].exists && !skeleton.exists }) != nil else {
            throw lost("The lists never showed")
        }
    }

    // MARK: - Fields

    func field(_ identifier: String) -> XCUIElement { app.descendants(matching: .any)[identifier].firstMatch }

    /// Puts the cursor in a field, and makes sure of it: what's written goes to whichever has it,
    /// and a touch that misses would leave it in the one before.
    private func putCursor(in identifier: String, across: CGFloat) throws -> XCUIElement {
        let place = field(identifier)
        try need(place, identifier)
        try reveal(place, identifier)
        try settled(place, identifier)
        step = "putting the cursor in \(identifier)"
        let hasCursor = NSPredicate(format: "hasKeyboardFocus == 1")
        let all = app.descendants(matching: .any).matching(identifier: identifier)
        for _ in 0..<3 {
            try stayInFront()
            place.coordinate(withNormalizedOffset: CGVector(dx: across, dy: 0.5)).tap()
            if time(upTo: 2, until: { all.matching(hasCursor).firstMatch.exists || all.containing(hasCursor).firstMatch.exists }) != nil { return place }
        }
        throw lost("The cursor never got to \(identifier)")
    }

    /// Writes at the end of a field, without taking out what it says.
    func write(_ text: String, in identifier: String) throws {
        _ = try putCursor(in: identifier, across: 0.5)
        step = "writing in \(identifier)"
        app.typeText(text)
    }

    /// Writes over what a field says.
    func rewrite(_ text: String, in identifier: String) throws {
        // At its right end, so that deleting takes all of it.
        let place = try putCursor(in: identifier, across: 0.95)
        step = "writing over \(identifier)"
        let old = place.value as? String ?? ""
        if !old.isEmpty, old != place.placeholderValue {
            app.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: old.count))
        }
        app.typeText(text)
    }

    /// The button on top of the sheet in front, by its words for VoiceOver.
    func sheetButton(_ label: String) -> XCUIElement {
        let all = app.navigationBars.buttons.matching(NSPredicate(format: "label == %@", label)).allElementsBoundByIndex
        return all.last(where: \.isHittable) ?? all.last ?? app.navigationBars.buttons[label].firstMatch
    }

    func save() throws {
        try need(app.navigationBars.buttons[t("Save")].firstMatch, "the Save button")
        step = "saving"
        sheetButton(t("Save")).tap()
    }

    func closeSheet() throws {
        try need(app.navigationBars.buttons["Close"].firstMatch, "the ✕ of the sheet")
        step = "closing the sheet"
        sheetButton("Close").tap()
    }

    /// The ✕, and yes to losing what was written.
    func discardSheet() throws {
        try closeSheet()
        try confirm(t("Discard Changes"))
    }

    /// Pulls a sheet down by its bar until it goes. More than once: with two heights, the first
    /// pull only takes it to the small one. False if it's still there.
    func pullAway(_ title: String) throws -> Bool {
        let bar = try need(app.navigationBars[title].firstMatch, "the sheet «\(title)»")
        for _ in 0..<3 where bar.exists {
            step = "pulling «\(title)» down"
            try drag(from: CGPoint(x: 0.5, y: bar.frame.midY / screenSize.height), to: CGPoint(x: 0.5, y: 0.97), speed: 1_500, hold: 0)
            _ = time(upTo: 1.5) { !bar.exists }
        }
        return !bar.exists
    }

    /// A sheet where someone writes: without changes it goes when it's pulled down, which also
    /// says that the pull is a good one, and with changes it stays, and its ✕ asks.
    func checkUnsaved(_ id: String, asking asks: String, _ sheet: String, in name: String, opening open: () throws -> Void) throws {
        try open()
        let goes = try pullAway(sheet)
        check(id, "«\(sheet)» without changes goes when it's pulled down", goes)
        if !goes { try closeSheet() }
        rest(0.8)
        try open()
        try write("Half done", in: name)
        let stays = try !pullAway(sheet)
        let words = stays ? field(name).value as? String ?? "" : "it's gone"
        check(id, "«\(sheet)» with changes stays, with what was written", stays && words.contains("Half done"), words)
        guard stays else { return }
        let bar = app.navigationBars[sheet].firstMatch
        try closeSheet()
        check(asks, "«\(sheet)» with changes: its ✕ asks", app.buttons[t("Discard Changes")].firstMatch.waitForExistence(timeout: 3) && bar.exists)
        rest(0.4)
        snap(asks, sheet == "New List" || sheet == "New Asset" ? "asks-new" : "asks-edit")
        try cancelQuestion(with: t("Discard Changes"))
        let still = bar.exists ? field(name).value as? String ?? "" : "it's gone"
        check(asks, "… and without a yes it stays, with what was written", still.contains("Half done"), still)
        try discardSheet()
        check(asks, "… and with a yes it closes", time(upTo: 4) { !bar.exists } != nil)
        rest(0.8)
    }

    // MARK: - Menus and lists

    /// Something of the «…» menu at the top.
    func more(_ title: String) throws {
        let menu = try need(app.navigationBars.buttons["More"].firstMatch, "the More menu")
        try settled(menu, "the More menu")
        menu.tap()
        let choice = try need(app.buttons[title].firstMatch, "«\(title)» in the menu")
        try settled(choice, "«\(title)»")
        choice.tap()
    }

    func filter(by tag: String) throws {
        try tap(app.navigationBars.buttons[t("Filter")].firstMatch, "the filter")
        let choice = try need(app.buttons[tag].firstMatch, "«\(tag)» in the filter")
        try settled(choice, "«\(tag)»")
        choice.tap()
    }

    func row(_ kind: String, _ name: String) -> XCUIElement {
        app.buttons.matching(identifier: kind).matching(NSPredicate(format: "label CONTAINS %@", name)).firstMatch
    }
    func listRow(_ name: String) -> XCUIElement { row("lists.row", name) }
    func assetRow(_ name: String) -> XCUIElement { row("assets.row", name) }

    /// How many rows there are on screen, by their first words.
    func rows(_ kind: String) throws -> [String] {
        try screen().filter { $0.identifier == kind && $0.type == .button }.map(\.label)
    }

    func openList(_ name: String) throws {
        let row = try reveal(listRow(name), "the list «\(name)»")
        try settled(row, "the list «\(name)»")
        row.tap()
        try need(app.navigationBars[name].firstMatch, "the list «\(name)», open")
        _ = time(upTo: 5) { !skeleton.exists }
    }

    func openAsset(_ name: String, in list: String) throws {
        try openList(list)
        let row = try reveal(assetRow(name), "the asset «\(name)»")
        try settled(row, "the asset «\(name)»")
        row.tap()
        try need(app.navigationBars[name].firstMatch, "the page of «\(name)»")
    }

    func goBack() throws {
        step = "going back"
        try stayInFront()
        app.navigationBars.buttons.element(boundBy: 0).tap()
    }

    /// One of the buttons under a row, pulling it to the left.
    func swipeAction(_ action: String, on row: XCUIElement, _ what: String) throws {
        try reveal(row, what)
        try settled(row, what)
        try stayInFront()
        let start = row.coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: 0.5))
        start.press(forDuration: 0.05, thenDragTo: start.withOffset(CGVector(dx: -150, dy: 0)), withVelocity: 500, thenHoldForDuration: 0.2)
        // The one beside the row: the bar on top can have an «Edit» of its own.
        let all = app.buttons.matching(NSPredicate(format: "label == %@", action))
        let line = row.frame.midY
        var beside: XCUIElement? { all.allElementsBoundByIndex.first { $0.frame.minY <= line && $0.frame.maxY >= line && $0.frame.width < app.frame.width / 2 } }
        guard time(upTo: 5, until: { beside != nil }) != nil, let button = beside else { throw lost("«\(action)» under \(what) never showed") }
        try settled(button, "«\(action)»")
        button.tap()
    }

    /// Drags a row by its handle over another one, in Edit.
    func move(_ name: String, over other: String) throws {
        // «Reorder Long-term, …» is what iOS calls each handle.
        func handle(_ name: String) -> XCUIElement {
            app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@ AND label CONTAINS %@", "Reorder", name)).firstMatch
        }
        let from = try need(handle(name), "the handle of «\(name)»"), to = try need(handle(other), "the handle of «\(other)»")
        try settled(from, "the handle")
        try stayInFront()
        from.press(forDuration: 0.6, thenDragTo: to, withVelocity: 200, thenHoldForDuration: 0.4)
    }

    func search(_ text: String) throws {
        let place = app.searchFields.firstMatch
        if !place.exists { try tap(app.buttons["Search"].firstMatch, "the search button") }
        try need(place, "the search field")
        try settled(place, "the search field")
        place.tap()
        let old = place.value as? String ?? ""
        if !old.isEmpty, old != place.placeholderValue { app.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: old.count)) }
        app.typeText(text)
        rest(0.6)
    }

    /// The system's alert with this title, and its text. Closes it.
    func readAlert(_ title: String) throws -> String {
        let alert = try need(app.alerts[title].firstMatch, "the alert «\(title)»")
        let words = alert.staticTexts.allElementsBoundByIndex.map(\.label).filter { $0 != title }.joined(separator: " ")
        try tap(alert.buttons[t("OK")].firstMatch, "OK")
        _ = time(upTo: 3) { !alert.exists }
        return words
    }

    /// A button of the question at the bottom or beside what was touched.
    func confirm(_ title: String) throws {
        // The one that isn't a menu or row behind it: the last to show is in front.
        try need(app.buttons[title].firstMatch, "«\(title)»")
        let all = app.buttons.matching(NSPredicate(format: "label == %@", title)).allElementsBoundByIndex
        guard let button = all.last(where: \.isHittable) else { throw lost("«\(title)» can't be tapped") }
        try settled(button, "«\(title)»")
        button.tap()
    }

    /// Whether a question is right above, below or over what it asks about, and not by another row.
    func isBeside(_ button: XCUIElement, _ row: XCUIElement) -> (Bool, String) {
        // Its own words go over its button.
        let words = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "Delete \u{201C}")).firstMatch
        let one = words.exists ? button.frame.union(words.frame) : button.frame, other = row.frame
        let gap = max(one.minY - other.maxY, other.minY - one.maxY)
        return (gap < 45, "\(Int(gap)) points away")
    }

    /// iOS gives a question no Cancel button if it hangs from what was touched: a tap outside
    /// closes it. `button` is one of its own, to tap far from it and to know that it's gone.
    func cancelQuestion(with button: String) throws {
        step = "cancelling the question with «\(button)»"
        let own = app.buttons.matching(NSPredicate(format: "label == %@", button))
        let cancel = app.buttons[t("Cancel")].firstMatch
        if cancel.waitForExistence(timeout: 1), cancel.isHittable {
            cancel.tap()
        } else {
            guard let one = own.allElementsBoundByIndex.last(where: \.isHittable) else { throw lost("There's no question with «\(button)»") }
            let isAbove = one.frame.midY < screenSize.height / 2
            // Not on the keyboard: with a question open it goes on writing.
            let below = min(0.84, (openArea.bottom - 30) / screenSize.height)
            try stayInFront()
            spot(CGPoint(x: 0.5, y: isAbove ? below : 0.12)).tap()
        }
        guard time(upTo: 4, until: { own.allElementsBoundByIndex.allSatisfy { !$0.isHittable } }) != nil else {
            throw lost("The question with «\(button)» didn't close")
        }
        rest(0.4)
    }

    // MARK: - Words and keys

    func unlock(with phrase: String = Pretend.phrase) throws {
        try waitForUnlock()
        try rewrite(phrase, in: "unlock.phrase")
        try tap(t("Access Vault"))
    }

    /// The share key of a vault, made like the server does.
    func shareKey(for phrase: String) -> String {
        func hash(_ text: String) -> String { SHA256.hash(data: Data(text.utf8)).map { String(format: "%02x", $0) }.joined() }
        return hash(hash(phrase) + ":share")
    }

    func openShared(_ key: String) throws {
        try waitForUnlock()
        let open = try reveal(app.buttons[t("Open a Shared Vault")].firstMatch, "Open a Shared Vault")
        open.tap()
        try write(key, in: "share.key")
        try need(app.navigationBars.buttons[t("Open")].firstMatch, "the Open button")
        sheetButton(t("Open")).tap()
    }
}
