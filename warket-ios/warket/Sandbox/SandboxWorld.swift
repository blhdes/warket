#if APP_SANDBOX
import CryptoKit
import Foundation

/// The invented vaults, and what the robot can read of them. The stand-ins of this folder
/// (server, web, clipboard, Keychain, files) read and change what's here.
///
/// Recipes: `normal` (signed in, a full vault), `empty` (signed in, nothing in it), `first`
/// (just installed), `legacy` (a build from before 1.0 left its key in the settings) and
/// `reinstalled` (the app was deleted, and its key is still in the Keychain). And the two of the
/// App Store screenshots, `store` and `storeFirst` (`SandboxStore`).
///
/// Orders, at launch (`SANDBOX_NET`) or while the app is away: `offline`, `online`, `readOnlyNet`
/// (it reads, but nothing can be saved) and `offlineAWhile` (fifteen seconds).
/// And `newList`: one is added from the website.
@MainActor
enum SandboxWorld {
    static let phrase = "river stone maple cloud ember quiet lantern meadow copper violet harbor signal"
    static let friendPhrase = "ocean paper silver garden window candle forest marble thunder pepper velvet comet"

    enum Net: String, Codable { case online, offline, readOnlyNet }

    // MARK: - What the robot reads

    struct Report: Encodable {
        struct Item: Encodable {
            let name: String, ticker: String, summary: String, notes: String, image: String
            let tags: [String], links: [String]
        }
        struct Group: Encodable { let name: String, tags: [String], assets: [Item] }

        var recipe = "", net = Net.online
        /// The vault of the last call.
        var lists: [Group] = []
        var isShared = false
        var reads = 0, writes = 0
        var clipboard = "", clipboardIsLocal = false, clipboardSeconds = 0
        /// Links the app wanted to open, and the ones it refused.
        var opened: [String] = [], refused: [String] = []
        var exported = "", exportedLists = 0, exportedAssets = 0
        var hasSavedKey = false
    }

    static var report = Report() { didSet { SandboxScreen.show(report) } }

    // MARK: - Starting

    private(set) static var isSlow = false
    /// The words the app makes, when they can't be any others.
    nonisolated(unsafe) private(set) static var nextPhrase: String?
    private static var hasAnswered = false

    /// How long the internet takes to answer. The robot starts looking some seconds after the
    /// app opens, so the first slow answer waits for it.
    static func delay(for url: URL) -> Double {
        defer { hasAnswered = true }
        guard isSlow else { return 0.15 }
        return !hasAnswered || url.host() == "quotes.example.com" ? 7 : 3
    }

    static var net: Net = .online { didSet { report.net = net } }

    static func start(from recipe: String?, isSlow: Bool, orders: [String: String]) {
        self.isSlow = isSlow
        nextPhrase = recipe == "storeFirst" ? SandboxStore.phrase : nil
        report = Report(recipe: recipe ?? "last time")
        if let order = orders["SANDBOX_NET"] { meanwhile(order) }

        let own = hash(phrase)
        if let recipe {
            let mine = switch recipe {
            case "empty": SandboxServer.Vault()
            case "store": SandboxStore.vault()
            default: fullVault()
            }
            SandboxServer.vaults = [own: mine, hash(friendPhrase): friendVault()]
            switch recipe {
            case "first", "storeFirst": break
            case "normal", "empty", "store":
                UserDefaults.standard.set(true, forKey: "warket.remember")
                SandboxKeychain.save(own, for: "vault_hash")
            case "legacy":
                UserDefaults.standard.set(true, forKey: "warket.remember")
                UserDefaults.standard.set(own, forKey: "warket.vault_hash")
            case "reinstalled":
                SandboxKeychain.save(own, for: "vault_hash")
            default: fatalError("[sandbox] there's no recipe «\(recipe)»")
            }
            SandboxServer.save()
        } else {
            SandboxServer.load()
        }
        SandboxServer.tell(about: own)
        SandboxKeychain.tell()
    }

    static func meanwhile(_ order: String) {
        // Something can only happen once while the app is away: this one ends by itself.
        if order == "offlineAWhile" {
            net = .offline
            Task {
                try? await Task.sleep(for: .seconds(15))
                net = .online
            }
            return
        }
        // Someone adds a list to this vault from the website.
        if order == "newList" {
            let own = hash(phrase)
            _ = SandboxServer.vaults[own]?.list("From the web", [])
            SandboxServer.save()
            SandboxServer.tell(about: own)
            return
        }
        guard let net = Net(rawValue: order) else { fatalError("[sandbox] don't understand «\(order)»") }
        self.net = net
    }

    static func hash(_ phrase: String) -> String {
        do { return try SeedPhrase.hash(phrase) } catch { fatalError("[sandbox] \(error)") }
    }

    static func shareKey(of vault: String) -> String {
        SHA256.hash(data: Data("\(vault):share".utf8)).map { String(format: "%02x", $0) }.joined()
    }

    // MARK: - The vaults

    private static func fullVault() -> SandboxServer.Vault {
        var vault = SandboxServer.Vault()
        let core = vault.list("Long-term", ["core", "stocks"])
        vault.asset(
            core, "Apple", "AAPL", "Phones, services and a lot of cash.", notes: """
            # Why I hold it
            Strong **services** growth and *steady* buybacks.

            ## To check
            - Margins each quarter
            - The [annual report](https://reports.example.com/apple)

            1. Read the filing
            2. Compare with last year

            > Never buy in a hurry.

            `cash / share`

            ```
            fair = eps * 22
            ```
            """,
            tags: ["tech", "us"], image: "https://images.example.com/apple.png",
            links: [
                Resource.make(title: "Investor relations", url: "https://investor.example.com"),
                Resource.make(title: "", url: "https://news.example.com/a-very-long-address/that-does-not-fit/in-one-line-of-the-screen"),
                Resource(title: "Call the broker", url: "tel:123456789", favicon: ""),
            ]
        )
        vault.asset(core, "Microsoft", "MSFT", "Cloud and office software.", tags: ["tech", "us"])
        vault.asset(core, "Nestlé", "NESN", "Food, coffee and water in nearly every country, with a dividend that has grown for decades and a price that rarely moves much.", tags: ["europe", "food"])
        vault.asset(core, "The unlisted family house by the sea with the long name", "", "", tags: [], image: "https://broken.example.com/house.png")

        let crypto = vault.list("Crypto", ["crypto", "risky"])
        vault.asset(crypto, "Bitcoin", "BTC", "Digital gold, maybe.", tags: ["coin"])
        // All of its notes are one link, so that wherever they're touched it's on it.
        vault.asset(crypto, "Ethereum", "ETH", "", notes: "[The long story of how it all started, told by the people who were there that winter and by many more who only wish they had been](https://story.example.com)", tags: ["coin", "platform"])

        let income = vault.list("Dividend ideas for when I retire and need a quiet monthly income", ["income", "stocks", "europe", "long"])
        vault.asset(
            income, "Coca-Cola", "KO", "Sugar and patience.", notes: """
            - Short
            - Long enough that no iPhone can fit it in one line of its notes

            1. Brief
            2. Just as long as the other one, so that it needs a second line too
            """, tags: ["food"]
        )

        _ = vault.list("Empty one", [])

        let funds = vault.list("Funds", ["core"])
        for number in 1...40 {
            vault.asset(funds, String(format: "Fund %02d", number), String(format: "FND%02d", number), number % 3 == 0 ? "" : "World index number \(number).", tags: number % 2 == 0 ? ["even"] : ["odd"])
        }

        let seeds = vault.list("Seeds 🌱", ["risky"])
        vault.asset(seeds, "Plug Power", "PLUG", "Hydrogen, one day.", notes: "| Year | Sales |\n|---|---|\n| 2025 | 900 |", tags: ["energy"])
        return vault
    }

    private static func friendVault() -> SandboxServer.Vault {
        var vault = SandboxServer.Vault()
        vault.isShared = true
        let picks = vault.list("Friend's picks", ["shared"])
        vault.asset(picks, "Tesla", "TSLA", "Cars and promises.", tags: ["cars"], links: [Resource.make(title: "Their page", url: "https://cars.example.com")])
        vault.asset(picks, "Ferrari", "RACE", "Fewer cars, more money.", tags: ["cars"])
        _ = vault.list("Friend's other list", [])
        return vault
    }
}

extension SandboxServer.Vault {
    mutating func list(_ name: String, _ tags: [String]) -> String {
        let id = UUID().uuidString.lowercased()
        let now = Date().ISO8601Format()
        lists.append(VaultList(id: id, name: name, tags: tags, position: (lists.map(\.position).max() ?? -1) + 1, createdAt: now, updatedAt: now))
        return id
    }

    mutating func asset(
        _ list: String, _ name: String, _ ticker: String, _ summary: String, notes: String = "", tags: [String],
        image: String? = nil, links: [Resource] = []
    ) {
        let last = assets.filter { $0.listId == list }.map(\.position).max() ?? -1
        assets.append(Asset(
            id: UUID().uuidString.lowercased(), listId: list, name: name, ticker: ticker, summary: summary, description: notes,
            tags: tags, resources: links, imageUrl: image, position: last + 1, createdAt: Date().ISO8601Format()
        ))
    }
}
#endif
