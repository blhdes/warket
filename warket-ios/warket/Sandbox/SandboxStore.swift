#if APP_SANDBOX
import UIKit

/// The vault of the App Store screenshots: months of someone's market research.
///
/// Recipes: `store` (signed in, all of it) and `storeFirst` (just installed, and the words it
/// makes are always the same). `StoreShots.swift` takes the pictures.
///
/// The links are real pages with their real titles (read on 2026-12-27), and the logos and icons
/// are the real ones: small, and only beside what they name. They aren't in the repo, which is
/// public: `device-test.sh shots` copies them from this app's `store.photos`, where there's also
/// a note of where each one comes from and its licence.
@MainActor
enum SandboxStore {
    /// Never used by anybody: they're seen by everyone who opens the App Store.
    static let phrase = "azure balcony april bamboo atlas beacon autumn baker anchor balloon aura bay"

    static func vault() -> SandboxServer.Vault {
        var vault = SandboxServer.Vault()
        core(&vault)
        // Only their names, tags and counts are seen.
        for (name, tags, count) in [
            ("chips & ai", ["tech", "growth"], 12),
            ("quiet income", ["dividends", "bonds"], 14),
            ("gold & other metals", ["safe", "macro"], 5),
            ("crypto, a small slice", ["risky"], 4),
            ("funds that just work", ["index", "lowcost"], 11),
            ("japan, slowly", ["asia", "stocks"], 8),
            ("clean energy ⚡", ["growth", "ideas"], 9),
            ("a flat by the sea 🌊", ["property", "someday"], 3),
            ("read before buying ☕", ["research"], 7),
        ] {
            let list = vault.list(name, tags)
            for number in 1...count { vault.asset(list, "\(name) \(number)", "", "", tags: []) }
        }
        return vault
    }

    private static func core(_ vault: inout SandboxServer.Vault) {
        let core = vault.list("the core", ["longterm", "watching"])
        vault.asset(core, "Microsoft", "MSFT", "Cloud, Office and a lot of patience.", tags: ["tech", "us"], image: image("microsoft.png"))
        vault.asset(core, "Gold", "XAU", "The one that does nothing, and that's the point.", notes: goldNotes, tags: ["safe", "macro", "slow"], image: image("gold.jpg"), links: goldLinks)
        vault.asset(core, "ASML", "ASML", "Nobody else makes the machines behind the smallest chips.", tags: ["tech", "europe"], image: image("asml.png"))
        vault.asset(core, "World index fund", "", "A bit of everything, every month.", notes: fundNotes, tags: ["index"])
        vault.asset(core, "Coca-Cola", "KO", "More than 60 years in a row raising its dividend.", tags: ["income", "us"], image: image("coca-cola.png"))
        vault.asset(core, "Sony", "SONY", "Games, music, films, and the eye inside many cameras.", tags: ["japan"], image: image("sony.png"))
        vault.asset(core, "Visa", "V", "A small toll on card payments, almost everywhere.", tags: ["payments", "us"], image: image("visa.png"))
        vault.asset(core, "Bitcoin", "BTC", "Small, on purpose. Read the bear case twice.", tags: ["risky"], image: image("bitcoin.png"))
        vault.asset(core, "Ethereum", "ETH", "Still learning what it's for.", tags: ["risky"], image: image("ethereum.png"))
    }

    // The figures are the World Gold Council's: gold.org, «Gold Demand Trends» (full year 2025) and «How Much Gold Has Been Mined?».
    private static let goldNotes = """
    ## Why I follow it
    Central banks bought **over 1,000 tonnes a year** from 2022 to 2024. *Why so much, and why now?*

    ## What I've learned
    - **March** · found the [reserves by country](https://www.gold.org/goldhub/data/gold-reserves-by-country)
    - **June** · read the ECB paper, twice
    - **November** · 863 tonnes in 2025: slower, not over

    > All the gold ever mined would fit in a cube 22.6 metres wide.

    ## My rules
    1. Read the quarterly report first
    2. Never more than **5%**
    3. No decisions on a Monday
    """

    private static let goldLinks = [
        Resource.make(title: "Gold Demand Trends", url: "https://www.gold.org/goldhub/research/gold-demand-trends"),
        Resource.make(title: "Gold demand: the role of the official sector and geopolitics", url: "https://www.ecb.europa.eu/press/other-publications/ire/focus/html/ecb.irebox202506_01~f93400a4aa.en.html"),
        Resource.make(title: "Mineral Commodity Summaries 2026", url: "https://pubs.usgs.gov/periodicals/mcs2026/mcs2026-gold.pdf"),
        Resource.make(title: "Central bank gold holdings are at a 50-year high. What’s behind the jump in reserves?", url: "https://theconversation.com/central-bank-gold-holdings-are-at-a-50-year-high-whats-behind-the-jump-in-reserves-284689"),
        Resource.make(title: "Kentucky Life | Fort Knox Gold", url: "https://www.pbs.org/video/fort-knox-gold-lxdfnm/"),
        Resource.make(title: "Gold production | Minerals", url: "https://ourworldindata.org/grapher/gold-production"),
        Resource.make(title: "GitHub - datasets/gold-prices: Gold prices data package", url: "https://github.com/datasets/gold-prices"),
        Resource.make(title: "Gold - Wikipedia", url: "https://en.wikipedia.org/wiki/Gold"),
    ]

    private static let fundNotes = """
    ## The plan
    The same amount **every month**. *Boring on purpose.*

    ## Before I change anything
    - Is it the fund, or is it me?
    - What would I tell a friend?
    - Sleep on it. Twice.
    """

    // MARK: - Pictures

    private static let host = "store.example.com"
    private static func image(_ file: String) -> String { "https://\(host)/\(file)" }

    /// The real picture of an asset or the real icon of a site, or nil if it's from the other vaults.
    static func picture(for url: URL) -> UIImage? {
        let domain = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first { $0.name == "domain" }?.value
        guard let file = domain.map({ "\($0).png" }) ?? (url.host() == host ? url.lastPathComponent : nil) else { return nil }
        let picture = UIImage(contentsOfFile: SandboxStart.storePhotos.appending(path: file).path)
        // A letter instead of a logo would go unseen until the App Store.
        if picture == nil, SandboxWorld.report.recipe == "store" { fatalError("[sandbox] there's no \(file) for the App Store") }
        return picture
    }
}
#endif
