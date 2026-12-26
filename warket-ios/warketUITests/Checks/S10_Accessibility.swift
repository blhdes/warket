//
//  S10_Accessibility.swift
//
//  Los ajustes de accesibilidad del iPhone, puestos de verdad: VoiceOver, y más contraste, menos transparencia y menos movimiento.
//

import XCTest

final class S10_Accessibility: SandboxCase {
    func test1_strongLight() throws { covers("C10.7"); try strong(SandboxCase.Look(name: "strong-light", isDark: false, isBold: true)) }
    func test2_strongDark() throws { covers("C10.7"); try strong(SandboxCase.Look(name: "strong-dark", isDark: true, isBold: true)) }

    /// The bold is only the test app's own, and iOS doesn't give it to every text: the real one is looked at by hand.
    private func strong(_ look: Look) throws {
        try changesSettings()
        try open(look: look)
        let looks = try now(until: { $0.looks.isBold && $0.looks.hasContrast && $0.looks.isOpaque && $0.looks.isStill }).looks
        guard looks.isBold, looks.hasContrast, looks.isOpaque, looks.isStill else { throw lost("The settings aren't all on: \(looks)") }
        try walk("C10.7", look)

        // The bar over the keyboard is glass too.
        try more(t("List"))
        try waitForLists()
        try openAsset("Apple", in: "Long-term")
        try more(t("Edit"))
        try write("!", in: "asset.notes")
        rest(0.8)
        try self.look("C10.7", at: "notes-bar", look)
        try discardSheet()
    }

    func test3_byEar() throws {
        covers("C10.6")
        try changesSettings()
        guard #available(iOS 27.0, *) else { throw lost("The robot can only turn VoiceOver on from iOS 27") }
        try open()
        try waitForLists()
        let voice = Voice(self)
        defer { note("C10.6", "What VoiceOver said, in order", .review, voice.story.joined(separator: "\n")) }
        try voice.on()

        voice.tell("the lists")
        _ = voice.listen()
        try make("New List", named: "By ear", in: "list.name", saying: "List name", voice)

        voice.tell("into the list")
        check("C10.6", "The new list is read by its name", voice.go(to: "By ear"))
        voice.press()
        check("C10.6", "… and two touches open it", app.navigationBars["By ear"].firstMatch.waitForExistence(timeout: 5))
        _ = voice.listen()
        try make("New Asset", named: "Heard", in: "asset.name", saying: "Name", voice)
        voice.tell("the asset in its list")
        check("C10.6", "The new asset is read by its name", voice.go(to: "Heard"))

        try voice.off()
        let world = try now(until: { $0.world.asset("Heard") != nil }).world
        check("C10.6", "Both are saved, made only by ear", world.list("By ear") != nil && world.asset("Heard") != nil)
        // The name of a symbol or of a piece of code, instead of words: «square.and.arrow.up», «asset.name».
        let raw = voice.story.filter { $0.range(of: #"(?<![/\w.])[a-z]+(\.[a-z]+)+(?![\w/])"#, options: .regularExpression) != nil && !$0.contains("example") }
        check("C10.6", "Nothing is read by its name in the code", raw.isEmpty, raw.joined(separator: "; "))
    }

    /// The + of a screen, its first field and Save, without looking.
    @available(iOS 27.0, *)
    private func make(_ button: String, named name: String, in identifier: String, saying label: String, _ voice: Voice) throws {
        voice.tell(button)
        check("C10.6", "«\(button)» is read", voice.go(to: button))
        voice.press()
        guard field(identifier).waitForExistence(timeout: 5) else { throw lost("Two touches on «\(button)» didn't open it") }
        rest(1)
        voice.tell("the sheet «\(button)»")
        let sheet = voice.listen()
        check("C10.6", "«\(button)»: its field is read as «\(label)»", voice.go(to: label, back: 30))
        if name == "Heard" { check("C10.6", "The address of the picture is read by its name", sheet.contains { $0.contains("Image URL") && $0.contains("Text field") }) }
        voice.press()
        step = "writing the name by ear"
        app.typeText(name)
        rest(0.6)
        check("C10.6", "«\(button)»: what's written is in the field", (field(identifier).value as? String ?? "").contains(name))
        check("C10.6", "«\(button)»: Save is read", voice.go(to: "Save", back: 30))
        snap("C10.6", "by-ear-\(name.lowercased())")
        voice.press()
        guard time(upTo: 6, until: { !field(identifier).exists }) != nil else { throw lost("Two touches on Save didn't close «\(button)»") }
        rest(1)
    }
}
