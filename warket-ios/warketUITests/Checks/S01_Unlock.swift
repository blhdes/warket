//
//  S01_Unlock.swift
//
//  Las 12 palabras: generarlas, guardarlas, entrar con ellas y seguir dentro.
//

import XCTest

final class S01_Unlock: SandboxCase {
    func test1_firstScreen() throws {
        covers("C1.1", "C1.2", "C1.13")
        try open(startOver: "first", look: .light)
        try waitForUnlock()
        rest(0.4)
        snap("C1.1", "first")
        note("C1.1", "The first screen can be read", .review, "Look at the picture")
        // The darkest dot of the name says its color: it was gray once, and nothing else notices.
        let name = app.staticTexts["warket"].firstMatch.frame, colors = picture()
        let dots = stride(from: 0.05, to: 0.95, by: 0.02).flatMap { x in [0.4, 0.5, 0.6, 0.7].map { CGPoint(x: name.minX + name.width * x, y: name.minY + name.height * $0) } }
        let darkest = dots.map { colors.color(at: $0).reduce(0, +) }.min() ?? 765
        check("C1.1", "Its name has the color of the text, not gray", darkest < 90, "darkest dot: \(darkest) of 765")
        check("C1.2", "Access Vault is off with nothing written", !app.buttons[t("Access Vault")].isEnabled)

        // It fits on this iPhone, so pulling must leave everything where it was.
        let title = app.staticTexts["warket"].firstMatch
        let before = try settled(title, "the title").minY
        let last = app.buttons[t("About & Privacy")].firstMatch
        let fits = last.exists && last.frame.maxY < app.buttons[t("Access Vault")].frame.minY
        try drag(from: CGPoint(x: 0.5, y: 0.6), to: CGPoint(x: 0.5, y: 0.35), hold: 0.3)
        let after = title.exists ? title.frame.minY : -1
        if fits {
            check("C1.13", "The first screen doesn't move when it all fits", abs(after - before) < 2, "\(before) before, \(after) after")
        } else {
            note("C1.13", "It doesn't fit on this iPhone, so it can move", .review, "\(before) before, \(after) after")
        }
    }

    func test2_generate() throws {
        covers("C1.3", "C1.4", "C1.5", "C1.6")
        try open(startOver: "first")
        try waitForUnlock()
        try tap(t("Generate New Phrase"))
        let first = phraseField.value as? String ?? ""
        try tap(t("Generate New Phrase"))
        let second = phraseField.value as? String ?? ""
        check("C1.3", "There are 12 words", first.split(separator: " ").count == 12 && second.split(separator: " ").count == 12)
        check("C1.3", "… and others the second time", first != second)

        check("C1.4", "Access Vault is off until they're saved", !app.buttons[t("Access Vault")].isEnabled)
        snap("C1.1", "generated")
        let before = try now()
        try tap(t("Copy Words"))
        check("C1.5", "It says «Copied»", sees(t("Copied"), within: 2))
        let copied = try now(until: { !$0.world.clipboard.isEmpty })
        check("C1.5", "The 12 words are on the clipboard", copied.world.clipboard == second)
        check("C1.5", "… only on this iPhone, for 2 minutes", copied.world.clipboardIsLocal && copied.world.clipboardSeconds == 120, "\(copied.world.clipboardSeconds) s")
        check("C1.5", "… and it vibrates", copied.senses.felt(since: before.senses).contains("success"))

        try flip(t("I saved my 12 words"))
        check("C1.4", "Once saved, it's on", time(upTo: 3) { app.buttons[t("Access Vault")].isEnabled } != nil)

        try write("x", in: "unlock.phrase")
        check("C1.6", "Changing a word takes the notice away", isGone(t("I saved my 12 words")))
    }

    func test3_wrongAndUntidy() throws {
        covers("C1.7", "C1.8")
        try open(startOver: "first")
        try unlock(with: "river stone maple")
        check("C1.7", "It says how many words there are", sees("got 3", within: 3))
        check("C1.7", "… and it stays out", !app.navigationBars["Lists"].exists)

        try rewrite("  River STONE maple  cloud ember quiet lantern meadow   copper violet harbor SIGNAL ", in: "unlock.phrase")
        try tap(t("Access Vault"))
        try waitForLists()
        check("C1.8", "Untidy words open the same vault", listRow("Long-term").waitForExistence(timeout: 5))
    }

    func test4_staysIn() throws {
        covers("C1.9", "C1.10")
        try open(startOver: "first")
        try unlock()
        try waitForLists()
        check("C1.9", "The key is saved", try now().world.hasSavedKey)
        try open(startOver: nil)
        try waitForLists()
        check("C1.9", "Closed and opened again, it's still in", listRow("Long-term").waitForExistence(timeout: 5))

        try open(startOver: "first")
        try waitForUnlock()
        try flip(t("Keep Me Signed In"))
        try unlock()
        try waitForLists()
        check("C1.10", "Without it, the key isn't saved", try !now().world.hasSavedKey)
        try open(startOver: nil)
        check("C1.10", "… and it asks for the words again", phraseField.waitForExistence(timeout: 8) && !app.navigationBars["Lists"].exists)
    }

    func test5_oldAndReinstalled() throws {
        covers("C1.11", "C1.12")
        try open(startOver: "legacy")
        try waitForLists()
        check("C1.11", "An older version's key still opens the vault", listRow("Long-term").waitForExistence(timeout: 5))
        check("C1.11", "… and it's in the Keychain now", try now().world.hasSavedKey)
        // Only the Keychain can open it now: the old copy went when it was moved.
        try open(startOver: nil)
        try waitForLists()

        try open(startOver: "reinstalled")
        check("C1.12", "A key left by a deleted app opens nothing", phraseField.waitForExistence(timeout: 8))
        check("C1.12", "… and it's deleted", try !now().world.hasSavedKey)
    }
}
