//
//  S05_Sharing.swift
//
//  Compartir la bóveda en solo lectura, y abrir la de otra persona con su clave.
//

import XCTest

final class S05_Sharing: SandboxCase {
    func test1_shareMine() throws {
        covers("C5.1")
        try open()
        try waitForLists()
        try more(t("Share Read-Only Key"))
        _ = try readAlert(t("Share Key Copied"))
        let world = try now().world
        check("C5.1", "The vault's key is on the clipboard", world.clipboard == shareKey(for: Pretend.phrase))
        check("C5.1", "… and the vault is shared", world.isShared)
    }

    func test2_openAnothers() throws {
        covers("C5.2", "C5.3", "C5.5", "C5.6")
        try open(startOver: "first")
        try openShared(shareKey(for: Pretend.friendKeyRecipe))
        try waitForLists()
        check("C5.2", "Their lists are there", listRow("Friend's picks").waitForExistence(timeout: 5))
        check("C5.3", "It says it's read-only", sees(t("Read-only"), within: 3))
        snap("C2.17", "shared")
        check("C5.3", "No Edit and no New List", !app.navigationBars.buttons["Edit"].exists && !app.buttons[t("New List")].exists)
        let start = listRow("Friend's picks").coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: 0.5))
        start.press(forDuration: 0.05, thenDragTo: start.withOffset(CGVector(dx: -150, dy: 0)), withVelocity: 500, thenHoldForDuration: 0.2)
        check("C5.3", "Nothing under a row", !app.buttons[t("Delete")].waitForExistence(timeout: 1.5))
        // With nothing under it, iOS takes the gesture as a touch and opens the list.
        if app.navigationBars["Friend's picks"].exists { try goBack() }
        try waitForLists()
        rest(0.6)

        app.navigationBars.buttons["More"].firstMatch.tap()
        try need(app.buttons[t("Exit Shared Vault")].firstMatch, "Exit Shared Vault")
        let forbidden = [t("Import Vault"), t("Share Read-Only Key"), t("Lock Vault"), "Delete Vault…"].filter { app.buttons[$0].exists }
        check("C5.3", "The menu has nothing that changes it", forbidden.isEmpty, forbidden.joined(separator: ", "))
        spot(CGPoint(x: 0.3, y: 0.85)).tap()
        rest(0.8)
        try openList("Friend's picks")
        check("C5.2", "And their assets", assetRow("Tesla").waitForExistence(timeout: 5))
        check("C5.3", "No Edit and no New Asset inside", !app.navigationBars.buttons["Edit"].exists && !app.buttons[t("New Asset")].exists)
        assetRow("Tesla").tap()
        try need(app.navigationBars["Tesla"].firstMatch, "the page of Tesla")
        check("C5.3", "Its page has no menu", !app.navigationBars.buttons["More"].exists)

        try open(startOver: nil)
        check("C5.6", "Closed and opened again, it isn't open any more", phraseField.waitForExistence(timeout: 8))
        try openShared(shareKey(for: Pretend.friendKeyRecipe))
        try waitForLists()
        try more(t("Exit Shared Vault"))
        check("C5.5", "Exit goes back to the first screen", phraseField.waitForExistence(timeout: 5))
        check("C5.5", "Nothing was written all this time", try now().world.writes == 0)
    }

    func test3_wrongKey() throws {
        covers("C5.4")
        try open(startOver: "first")
        try openShared("not a key")
        check("C5.4", "Something that isn't a key says so", sees(t("Invalid or expired share key."), within: 4))
        try rewrite(String(repeating: "ab", count: 32), in: "share.key")
        let before = try now()
        sheetButton(t("Open")).tap()
        let after = try now(until: { $0.senses.feltCount > before.senses.feltCount })
        check("C5.4", "One that nobody has says so too", sees(t("Invalid or expired share key."), within: 4) && after.senses.felt(since: before.senses) == ["error"])
        snap("C2.17", "wrong-key")
        check("C5.4", "… and nothing opens", !app.navigationBars["Lists"].exists)
    }
}
