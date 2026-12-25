//
//  Pretend.swift
//
//  What the robot knows about warket. The invented vaults have the same names
//  here as in the app's Sandbox folder (SandboxWorld.swift).
//

import XCTest

enum Pretend {
    /// The app is in English only.
    static let language = "en"
    static let sourceLanguage = "en"

    static let phrase = "river stone maple cloud ember quiet lantern meadow copper violet harbor signal"
    static let lists = ["Long-term", "Crypto", "Dividend ideas for when I retire and need a quiet monthly income", "Empty one", "Funds", "Seeds 🌱"]
    /// What the server gives for that phrase and for the friend's.
    static let friendKeyRecipe = "ocean paper silver garden window candle forest marble thunder pepper velvet comet"
}

/// The same as `SandboxWorld.Report`, in the app.
struct World: Decodable {
    struct Item: Decodable, Equatable {
        let name: String, ticker: String, summary: String, notes: String, image: String
        let tags: [String], links: [String]
    }
    struct Group: Decodable, Equatable { let name: String, tags: [String], assets: [Item] }

    let recipe: String, net: String
    let lists: [Group]
    let isShared: Bool
    let reads: Int, writes: Int
    let clipboard: String, clipboardIsLocal: Bool, clipboardSeconds: Int
    let opened: [String], refused: [String]
    let exported: String, exportedLists: Int, exportedAssets: Int
    let hasSavedKey: Bool

    var names: [String] { lists.map(\.name) }
    func list(_ name: String) -> Group? { lists.first { $0.name == name } }
    func asset(_ name: String) -> Item? { lists.flatMap(\.assets).first { $0.name == name } }
}
