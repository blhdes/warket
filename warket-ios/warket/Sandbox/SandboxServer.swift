#if APP_SANDBOX
import Foundation

/// The warket server, invented: the same routes, answers and rules as `server/API.md`, on the
/// vaults of `SandboxWorld`. They're kept in a file of the test app, for «closed and opened again».
@MainActor
enum SandboxServer {
    struct Vault: Codable {
        var lists: [VaultList] = [], assets: [Asset] = [], isShared = false
    }

    struct Refusal: Error { let status: Int, code: String, message: String }

    /// By their hash, the one the 12 words give.
    static var vaults: [String: Vault] = [:]
    private static let file = URL.applicationSupportDirectory.appending(path: "vaults.json")

    static func save() {
        do { try JSONEncoder().encode(vaults).write(to: file, options: .atomic) } catch { fatalError("[sandbox] couldn't save the vaults: \(error)") }
    }

    static func load() {
        guard FileManager.default.fileExists(atPath: file.path) else { return }
        do { vaults = try JSONDecoder().decode([String: Vault].self, from: Data(contentsOf: file)) } catch { fatalError("[sandbox] couldn't read the vaults: \(error)") }
    }

    static func tell(about hash: String) {
        let vault = vaults[hash] ?? Vault()
        SandboxWorld.report.isShared = vault.isShared
        SandboxWorld.report.lists = sorted(vault.lists).map { list in
            SandboxWorld.Report.Group(name: list.name, tags: list.tags, assets: assets(of: list.id, in: vault).map {
                .init(name: $0.name, ticker: $0.ticker, summary: $0.summary, notes: String($0.description.prefix(400)), image: $0.imageUrl ?? "",
                      tags: $0.tags, links: $0.resources.map { "\($0.title)|\($0.url)" })
            })
        }
    }

    // MARK: - Answering

    /// The answer's status and body, for a call that reached the server.
    static func answer(_ request: URLRequest) -> (Int, Data) {
        do {
            return try route(request)
        } catch let refusal as Refusal {
            return (refusal.status, json(["error": ["code": refusal.code, "message": refusal.message]]))
        } catch {
            fatalError("[sandbox] \(request.httpMethod ?? "") \(request.url?.path ?? ""): \(error)")
        }
    }

    private static func route(_ request: URLRequest) throws -> (Int, Data) {
        let method = request.httpMethod ?? "GET"
        let path = (request.url?.path ?? "").split(separator: "/").map(String.init)
        let query = request.url.flatMap { URLComponents(url: $0, resolvingAgainstBaseURL: false) }?.queryItems ?? []
        let words = (request.value(forHTTPHeaderField: "Authorization") ?? "").split(separator: " ").map(String.init)
        guard words.count == 2, VaultAccess.isValidKey(words[1]) else {
            throw Refusal(status: 401, code: "unauthorized", message: "Missing or malformed Authorization header.")
        }

        var hash = words[1]
        if words[0] == "Share" {
            guard let owner = vaults.first(where: { $0.value.isShared && SandboxWorld.shareKey(of: $0.key) == words[1] })?.key else {
                throw Refusal(status: 404, code: "share_not_found", message: "Invalid or expired share key.")
            }
            guard method == "GET" else { throw Refusal(status: 403, code: "read_only", message: "A shared vault is read-only.") }
            hash = owner
        }
        var vault = vaults[hash] ?? Vault()
        if method == "GET" { SandboxWorld.report.reads += 1 } else { SandboxWorld.report.writes += 1 }
        defer {
            if method != "GET" { vaults[hash] = vault; save() }
            tell(about: hash)
        }
        let body = try request.httpBody.map { try JSONSerialization.jsonObject(with: $0) as? [String: Any] ?? [:] } ?? [:]
        guard path.first == "v1" else { throw missing("Route") }

        switch (method, path.count > 1 ? path[1] : "", path.count) {
        case ("GET", "session", 2): return (200, json(["mode": words[0] == "Share" ? "shared" : "owner"]))

        case ("GET", "lists", 2):
            return (200, try encode(sorted(vault.lists).map { ListAnswer(list: $0, count: assets(of: $0.id, in: vault).count) }))
        case ("POST", "lists", 2):
            let id = vault.list(try name(body), tags(body))
            return (201, try encode(vault.lists.first { $0.id == id }))
        case ("PUT", "lists", 3) where path[2] == "order":
            let ids = body["ids"] as? [String] ?? []
            guard Set(ids) == Set(vault.lists.map(\.id)), ids.count == vault.lists.count else { throw badOrder }
            for place in vault.lists.indices { vault.lists[place].position = ids.firstIndex(of: vault.lists[place].id) ?? 0 }
            return (204, Data())
        case ("PATCH", "lists", 3):
            guard let place = vault.lists.firstIndex(where: { $0.id == path[2] }) else { throw missing("List") }
            if body["name"] != nil { vault.lists[place].name = try name(body) }
            if body["tags"] != nil { vault.lists[place].tags = tags(body) }
            return (200, try encode(vault.lists[place]))
        case ("DELETE", "lists", 3):
            guard vault.lists.contains(where: { $0.id == path[2] }) else { throw missing("List") }
            vault.lists.removeAll { $0.id == path[2] }
            vault.assets.removeAll { $0.listId == path[2] }
            return (204, Data())

        case ("GET", "lists", 4) where path[3] == "assets":
            guard vault.lists.contains(where: { $0.id == path[2] }) else { throw missing("List") }
            return (200, try encode(assets(of: path[2], in: vault)))
        case ("POST", "lists", 4) where path[3] == "assets":
            guard vault.lists.contains(where: { $0.id == path[2] }) else { throw missing("List") }
            vault.asset(path[2], try name(body), "", "", tags: [])
            try change(&vault.assets[vault.assets.count - 1], with: body)
            return (201, try encode(vault.assets.last))
        case ("PUT", "lists", 5) where path[4] == "order":
            let ids = body["ids"] as? [String] ?? [], here = vault.assets.filter { $0.listId == path[2] }.map(\.id)
            guard Set(ids) == Set(here), ids.count == here.count else { throw badOrder }
            for place in vault.assets.indices { if let at = ids.firstIndex(of: vault.assets[place].id) { vault.assets[place].position = at } }
            return (204, Data())

        case ("GET", "assets", 3) where path[2] == "index":
            return (200, json(vault.assets.map { ["list_id": $0.listId, "name": $0.name, "ticker": $0.ticker] }))
        case ("PATCH", "assets", 3):
            guard let place = vault.assets.firstIndex(where: { $0.id == path[2] }) else { throw missing("Asset") }
            try change(&vault.assets[place], with: body)
            return (200, try encode(vault.assets[place]))
        case ("DELETE", "assets", 3):
            guard vault.assets.contains(where: { $0.id == path[2] }) else { throw missing("Asset") }
            vault.assets.removeAll { $0.id == path[2] }
            return (204, Data())

        case ("GET", "export", 2):
            let wanted = query.first { $0.name == "lists" }?.value?.split(separator: ",").map(String.init)
            let lists = sorted(vault.lists).filter { wanted?.contains($0.id) ?? true }
            return (200, try encode(VaultExport(version: 1, app: "warket", exportedAt: Date().ISO8601Format(), lists: lists.map { list in
                ExportedList(name: list.name, tags: list.tags, assets: assets(of: list.id, in: vault).map {
                    ExportedAsset(name: $0.name, ticker: $0.ticker, summary: $0.summary, description: $0.description,
                                  tags: $0.tags, resources: $0.resources, imageUrl: $0.imageUrl)
                })
            })))
        case ("POST", "import", 2):
            guard let data = request.httpBody else { throw Refusal(status: 400, code: "invalid_json", message: "The file is empty.") }
            var newLists = 0, newAssets = 0
            for list in try JSONDecoder().decode(VaultExport.self, from: data).lists {
                // Only new lists count, like the real one.
                let same = sorted(vault.lists).first { $0.name.lowercased() == list.name.lowercased() }
                if same == nil { newLists += 1 }
                let id = same?.id ?? vault.list(list.name, list.tags)
                for one in list.assets {
                    vault.asset(id, one.name, one.ticker, one.summary, notes: one.description, tags: one.tags, image: one.imageUrl, links: one.resources)
                    newAssets += 1
                }
            }
            return (200, json(["lists_imported": newLists, "assets_imported": newAssets]))

        case ("PUT", "share", 2):
            vault.isShared = true
            return (200, json(["share_key": SandboxWorld.shareKey(of: hash)]))
        case ("DELETE", "vault", 2):
            vault = Vault()
            return (204, Data())
        default:
            throw missing("Route")
        }
    }

    // MARK: - Its rules

    private static var badOrder: Refusal { Refusal(status: 400, code: "invalid_order", message: "The order does not match the saved items. Reload and try again.") }
    private static func missing(_ what: String) -> Refusal { Refusal(status: 404, code: "not_found", message: "\(what) not found.") }

    private static func name(_ body: [String: Any]) throws -> String {
        let name = (body["name"] as? String ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { throw Refusal(status: 400, code: "invalid_input", message: "Name is required.") }
        guard name.unicodeScalars.count <= 200 else { throw Refusal(status: 400, code: "invalid_input", message: "Name is longer than 200 characters.") }
        return name
    }

    private static func tags(_ body: [String: Any]) -> [String] {
        var all: [String] = []
        for tag in body["tags"] as? [String] ?? [] {
            let tag = tag.trimmingCharacters(in: .whitespaces).lowercased()
            if !tag.isEmpty, !all.contains(tag) { all.append(tag) }
        }
        return all
    }

    private static func change(_ asset: inout Asset, with body: [String: Any]) throws {
        if body["name"] != nil { asset.name = try name(body) }
        if let ticker = body["ticker"] as? String { asset.ticker = ticker.trimmingCharacters(in: .whitespaces).uppercased() }
        if let summary = body["summary"] as? String {
            guard summary.unicodeScalars.count <= 250 else { throw Refusal(status: 400, code: "invalid_input", message: "Summary is longer than 250 characters.") }
            asset.summary = summary
        }
        if let notes = body["description"] as? String { asset.description = notes }
        if body["tags"] != nil { asset.tags = tags(body) }
        if let links = body["resources"] as? [[String: Any]] {
            asset.resources = links.map { Resource(title: $0["title"] as? String ?? "", url: $0["url"] as? String ?? "", favicon: $0["favicon"] as? String ?? "") }
        }
        if let image = body["image_url"] as? String { asset.imageUrl = image.isEmpty ? nil : image }
    }

    private static func sorted(_ lists: [VaultList]) -> [VaultList] { lists.sorted { $0.position < $1.position } }
    private static func assets(of list: String, in vault: Vault) -> [Asset] { vault.assets.filter { $0.listId == list }.sorted { $0.position < $1.position } }

    private struct ListAnswer: Encodable {
        let list: VaultList, count: Int
        private enum Keys: String, CodingKey { case count = "asset_count" }
        func encode(to encoder: Encoder) throws {
            try list.encode(to: encoder)
            var more = encoder.container(keyedBy: Keys.self)
            try more.encode(count, forKey: .count)
        }
    }

    private static func encode(_ thing: some Encodable) throws -> Data { try JSONEncoder().encode(thing) }
    private static func json(_ thing: Any) -> Data {
        do { return try JSONSerialization.data(withJSONObject: thing) } catch { fatalError("[sandbox] \(error)") }
    }
}
#endif
