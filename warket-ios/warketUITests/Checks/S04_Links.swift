//
//  S04_Links.swift
//
//  Los enlaces de una ficha: abrirlos, copiarlos y compartirlos. Nada se abre de verdad.
//

import XCTest

final class S04_Links: SandboxCase {
    private func link(_ words: String) throws -> XCUIElement {
        let row = try reveal(app.buttons.matching(NSPredicate(format: "label CONTAINS %@", words)).firstMatch, "the link «\(words)»")
        try settled(row, "the link «\(words)»")
        return row
    }

    func test1_open() throws {
        covers("C4.1", "C4.2", "C4.5")
        try open()
        try waitForLists()
        try openAsset("Apple", in: "Long-term")
        let inside = try reveal(app.links["annual report"].firstMatch, "the link in the notes")
        try settled(inside, "the link in the notes")
        inside.tap()
        check("C4.5", "The link in the notes opens its page", try now(until: { !$0.world.opened.isEmpty }).world.opened == ["https://reports.example.com/apple"], try now().world.opened.joined(separator: ", "))

        try link("Investor relations").tap()
        check("C4.1", "A link opens its page", try now(until: { $0.world.opened.count == 2 }).world.opened.last == "https://investor.example.com")
        try link("Call the broker").tap()
        let words = try readAlert(t("Can't Open Link"))
        check("C4.2", "A phone number says why it doesn't open", words.contains("Only web links"), words)
        check("C4.2", "… and doesn't", try now().world.opened.count == 2)
    }

    func test2_copyAndShare() throws {
        covers("C4.3", "C4.4")
        try open()
        try waitForLists()
        try openAsset("Apple", in: "Long-term")
        try link("Investor relations").press(forDuration: 1.2)
        try confirm(t("Copy Link"))
        check("C4.3", "The address is on the clipboard", try now(until: { !$0.world.clipboard.isEmpty }).world.clipboard == "https://investor.example.com")

        rest(0.8)
        try link("Investor relations").press(forDuration: 1.2)
        try confirm("Share…")
        let shared = try need(app.staticTexts["sandbox.share.title"].firstMatch, "the share menu")
        check("C4.4", "The address is what's shared", shared.label == "https://investor.example.com", shared.label)
    }
}
