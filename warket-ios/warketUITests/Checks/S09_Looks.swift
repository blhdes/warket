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
