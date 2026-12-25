//
//  S07_Account.swift
//
//  Bloquear la bóveda, borrarla entera, y la pantalla About.
//

import XCTest

final class S07_Account: SandboxCase {
    func test1_lock() throws {
        covers("C7.1", "C7.2")
        try open()
        try waitForLists()
        try more(t("Lock Vault"))
        check("C7.1", "It asks before", sees(t("You will need your 12 words to get back in."), within: 4))
        try cancelQuestion(with: t("Lock Vault"))
        check("C7.1", "With Cancel it's still in", listRow("Long-term").waitForExistence(timeout: 3) && !phraseField.exists)
        try more(t("Lock Vault"))
        try confirm(t("Lock Vault"))
        check("C7.2", "It goes to the first screen", phraseField.waitForExistence(timeout: 5))
        check("C7.2", "The key isn't saved any more", try !now().world.hasSavedKey)
        try open(startOver: nil)
        check("C7.2", "Closed and opened again, it's still locked", phraseField.waitForExistence(timeout: 8))
    }

    func test2_deleteVault() throws {
        covers("C7.3", "C7.4", "C7.5")
        try open()
        try waitForLists()
        try more("Delete Vault…")
        check("C7.3", "It explains what goes", sees(t("Delete everything in this vault?"), within: 4))
        rest(0.6)
        snap("C2.17", "delete-vault")
        let red = app.buttons.matching(NSPredicate(format: "label == %@", t("Delete Vault"))).firstMatch
        try tap(red, "Delete Vault")
        check("C7.3", "It asks a second time", app.buttons[t("Delete Forever")].firstMatch.waitForExistence(timeout: 4))
        try cancelQuestion(with: t("Delete Forever"))
        check("C7.3", "With Cancel nothing is deleted", try now().world.lists.count == 6)
        try tap(red, "Delete Vault")
        try confirm(t("Delete Forever"))
        check("C7.4", "Everything is deleted", try now(until: { $0.world.lists.isEmpty }).world.lists.isEmpty)
        check("C7.4", "… and it goes to the first screen", phraseField.waitForExistence(timeout: 6))
        try unlock()
        try waitForLists()
        check("C7.5", "The same words open an empty vault", sees(t("No Lists Yet"), within: 5))
    }

    func test3_about() throws {
        covers("C7.6")
        try open(startOver: "first")
        try waitForUnlock()
        try reveal(app.buttons[t("About & Privacy")].firstMatch, "About & Privacy").tap()
        try needScreen(t("About"))
        check("C7.6", "It says the version", sees("Version 1", within: 2))
        rest(0.6)
        snap("C2.17", "about")
        try reveal(app.buttons[t("Privacy Policy")].firstMatch, "Privacy Policy").tap()
        try reveal(app.buttons[t("Support")].firstMatch, "Support").tap()
        let opened = try now(until: { $0.world.opened.count == 2 }).world.opened
        check("C7.6", "Privacy and support open their pages", opened == ["https://asset-cafe.vercel.app/privacy", "https://asset-cafe.vercel.app/support"], opened.joined(separator: ", "))
    }
}
