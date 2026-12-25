//
//  S08_Errors.swift
//
//  Sin conexión, con fallos al guardar y con la conexión lenta. El iPhone sigue conectado: solo es la app.
//

import XCTest

final class S08_Errors: SandboxCase {
    func test1_listsOffline() throws {
        covers("C8.1")
        try open(orders: ["NET": "offlineAWhile"])
        check("C8.1", "It says there's no connection", sees(t("Couldn't Load Lists"), within: 8) && sees("Check your connection"))
        snap("C2.17", "offline")
        try tap(t("Try Again"))
        check("C8.1", "Still without it, it says so again", sees(t("Couldn't Load Lists"), within: 6))
        try now(within: 25, until: { $0.world.net == "online" })
        try tap(t("Try Again"))
        check("C8.1", "Once it's back, the lists load", listRow("Long-term").waitForExistence(timeout: 8))
    }

    func test2_assetsOffline() throws {
        covers("C8.2")
        try open(away: "offlineAWhile")
        try waitForLists()
        try leaveAndComeBack()
        try tap(listRow("Crypto"), "Crypto")
        check("C8.2", "It says there's no connection", sees(t("Couldn't Load Assets"), within: 8))
        try now(within: 20, until: { $0.world.net == "online" })
        try tap(t("Try Again"))
        check("C8.2", "Once it's back, Try Again loads them", assetRow("Bitcoin").waitForExistence(timeout: 8))
    }

    func test3_savingFails() throws {
        covers("C8.3", "C8.4", "C8.5", "C8.6")
        try open(orders: ["NET": "readOnlyNet"])
        try waitForLists()
        let before = try now()

        try tap(app.buttons[t("New List")].firstMatch, "New List")
        try write("Important", in: "list.name")
        try write("draft", in: "tag.draft")
        try save()
        let words = try readAlert(t("Couldn't Save"))
        check("C8.3", "It says why", words.contains("Check your connection"), words)
        check("C8.3", "What was written is still there", field("list.name").value as? String == "Important" && field("tag.draft").value as? String == "draft")
        check("C8.3", "… and it vibrates as an error", try now().senses.felt(since: before.senses).contains("error"))
        try discardSheet()
        _ = time(upTo: 4) { !field("list.name").exists }

        try swipeAction(t("Delete"), on: listRow("Crypto"), "the list Crypto")
        try confirm("Delete List & 2 Assets")
        _ = try readAlert(t("Couldn't Delete List"))
        check("C8.4", "Nothing is deleted, and it's on screen", try now().world.lists.count == 6 && listRow("Crypto").waitForExistence(timeout: 4))

        try tap(app.navigationBars.buttons["Edit"].firstMatch, "Edit")
        try move("Crypto", over: "Long-term")
        _ = try readAlert(t("Couldn't Save the Order"))
        let isBack = time(upTo: 5) { (try? rows("lists.row").first?.contains("Long-term")) == true }
        check("C8.5", "The order from before comes back", isBack != nil, try rows("lists.row").first ?? "no rows")
        try tap(app.navigationBars.buttons["Done"].firstMatch, "Done")

        try more("Delete Vault…")
        try tap(app.buttons.matching(NSPredicate(format: "label == %@", t("Delete Vault"))).firstMatch, "Delete Vault")
        try confirm(t("Delete Forever"))
        check("C8.6", "It says so in the sheet", sees("Check your connection", within: 6))
        try closeSheet()
        check("C8.6", "… and it's still in, with everything", try now().world.lists.count == 6 && listRow("Long-term").waitForExistence(timeout: 5))
    }

    /// Grey shapes, and none of iOS's wheels.
    private func isWaiting() -> Bool {
        skeleton.waitForExistence(timeout: 2.5) && !app.activityIndicators.firstMatch.exists
    }

    func test4_slow() throws {
        covers("C8.7")
        try open(isSlow: true)
        check("C8.7", "Lists shows the shape of what's coming, and no wheel", isWaiting())
        check("C8.7", "… and then the lists", listRow("Long-term").waitForExistence(timeout: 10) && !skeleton.exists)
        try tap(listRow("Long-term"), "Long-term")
        check("C8.7", "The same with its assets", isWaiting())
        check("C8.7", "… and then the assets", assetRow("Apple").waitForExistence(timeout: 10) && !skeleton.exists)
    }

    func test5_slowButtons() throws {
        covers("C8.8")
        try open(startOver: "first", isSlow: true)
        try openShared(shareKey(for: Pretend.friendKeyRecipe))
        check("C8.8", "It says it's checking the key", sees(t("Checking the key…"), within: 2))
        check("C8.8", "… and Open is off meanwhile", !sheetButton(t("Open")).isEnabled && !app.activityIndicators.firstMatch.exists)
        try waitForLists(within: 20)

        try open(isSlow: true)
        try waitForLists(within: 20)
        try more("Delete Vault…")
        try tap(app.buttons.matching(NSPredicate(format: "label == %@", t("Delete Vault"))).firstMatch, "Delete Vault")
        try confirm(t("Delete Forever"))
        let deleting = app.buttons[t("Deleting…")].firstMatch
        check("C8.8", "It says it's deleting, and it's off", deleting.waitForExistence(timeout: 2) && !deleting.isEnabled && !app.activityIndicators.firstMatch.exists)
        check("C8.8", "… and then it's done", phraseField.waitForExistence(timeout: 10))
    }
}
