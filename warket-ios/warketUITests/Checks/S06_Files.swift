//
//  S06_Files.swift
//
//  Exportar la bóveda a un archivo e importarlo, con una ventana inventada en vez de Archivos.
//

import XCTest

final class S06_Files: SandboxCase {
    private func importing(_ file: String) throws {
        try more(t("Import Vault"))
        let button = try need(app.buttons["sandbox.import.\(file)"].firstMatch, "the file «\(file)»")
        try settled(button, "the file")
        button.tap()
    }

    func test1_export() throws {
        covers("C6.1", "C6.5")
        try open()
        try waitForLists()
        let before = try now().world
        try more(t("Export Vault"))
        try tap(app.buttons["sandbox.export.save"].firstMatch, "Save")
        let after = try now(until: { !$0.world.exported.isEmpty }).world
        let day = DateFormatter()
        day.locale = Locale(identifier: "en_US_POSIX")
        day.dateFormat = "yyyy-MM-dd"
        check("C6.1", "The file has today's date", after.exported == "warket-export-\(day.string(from: Date())).json", after.exported)
        check("C6.1", "… and the whole vault", after.exportedLists == 6 && after.exportedAssets == before.lists.map(\.assets.count).reduce(0, +), "\(after.exportedLists) lists, \(after.exportedAssets) assets")

        // The same file, into the vault once it's empty.
        rest(0.8)
        try more("Delete Vault…")
        try tap(app.buttons.matching(NSPredicate(format: "label == %@", t("Delete Vault"))).firstMatch, "Delete Vault")
        try confirm(t("Delete Forever"))
        try unlock()
        try waitForLists()
        check("C6.5", "The vault is empty before", try now().world.lists.isEmpty)
        try importing("exported")
        _ = try readAlert(t("Import Complete"))
        let again = try now(until: { $0.world.lists.count == 6 }).world
        check("C6.5", "Everything is back as it was", again.lists == before.lists, "\(again.lists.count) lists")
    }

    func test2_import() throws {
        covers("C6.2", "C6.3", "C6.4")
        try open()
        try waitForLists()
        try importing("new")
        let words = try readAlert(t("Import Complete"))
        check("C6.2", "It says how many", words.contains("1 list, 2 assets."), words)
        let one = try now(until: { $0.world.lists.count == 7 }).world
        check("C6.2", "The new list goes last, with its two assets", one.names.last == "From a file" && one.lists.last?.assets.map(\.name) == ["Sony", "Nintendo"])

        try importing("merge")
        let single = try readAlert(t("Import Complete"))
        check("C6.2", "… and «1 asset», not «1 assets»", single.contains("0 lists, 1 asset."), single)
        let two = try now(until: { $0.world.asset("Solana") != nil }).world
        check("C6.3", "The asset joins the list there was", two.lists.count == 7 && two.list("Crypto")?.assets.map(\.name) == ["Bitcoin", "Ethereum", "Solana"], two.list("Crypto")?.assets.map(\.name).joined(separator: ", ") ?? "")

        try importing("broken")
        let broken = try readAlert(t("Couldn't Import"))
        check("C6.4", "A file that isn't a vault says so", broken.contains("Invalid or unrecognized file"), broken)
        try importing("noName")
        let noName = try readAlert(t("Couldn't Import"))
        check("C6.4", "One with a nameless asset says which", noName.contains("Half a list") && noName.contains("asset 1"), noName)
        check("C6.4", "… and nothing changed", try now().world.lists == two.lists)
    }
}
