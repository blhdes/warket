import Foundation
import LinkPresentation
import PDFKit

/// Fetches a web page's title for the "Add resource" flow, always from the site itself: no other
/// service gets to know the link, unlike in the web app (`src/lib/fetchTitle.ts`), where
/// browsers can't read other sites without one.
enum TitleFetcher {
    private static let timeout: TimeInterval = 8
    /// The server takes 500 at most, and more than this doesn't help as a name.
    private static let limit = 200
    /// A heavier file isn't downloaded only to read its title: 10 MB.
    private static let heaviest = 10_000_000

    /// Returns a cleaned title, or `nil` if every strategy fails. The page as it comes is the
    /// quickest and the most exact. What it can't read (pages made of scripts, or that only open
    /// for a browser) goes to the system's own link previews. A file with no title in it has its name.
    static func fetch(_ rawURL: String) async -> String? {
        guard let url = normalized(rawURL) else { return nil }
        if let post = await tryPost(url) { return post }
        let (direct, landed) = await tryDirect(url)
        if landed != url, let post = await tryPost(landed) { return post }
        // As they come, the pages of X and Reddit only say the name of the site.
        let isUseful = { title in [url, landed].allSatisfy { isUseful(title, for: $0) } }
        if postService(for: landed) == nil, let direct, isUseful(direct) { return direct }
        if !Task.isCancelled, let preview = await tryPreview(url), isUseful(preview) { return preview }
        return landed.pathExtension.lowercased() == "pdf" ? landed.lastPathComponent : nil
    }

    /// The same, giving up after `seconds`, for when someone is waiting to add the link.
    static func fetch(_ rawURL: String, within seconds: Double) async -> String? {
        await withTaskGroup(of: String?.self) { group in
            group.addTask { await fetch(rawURL) }
            group.addTask {
                // `try?` only skips the cancellation once the title has arrived.
                try? await Task.sleep(for: .seconds(seconds))
                return nil
            }
            let first = await group.next() ?? nil
            group.cancelAll()
            return first
        }
    }

    /// False for a page that only wants proof of being a person, for a title with codes still in
    /// it («Caf&eacute;»), and for a bare site name («Reddit», «X») on an inner page: the address
    /// tells more than those.
    static func isUseful(_ title: String, for url: URL) -> Bool {
        let title = title.lowercased()
        let walls = [
            "just a moment", "un momento", "verifying", "please wait", "access denied", "are you a robot", "robot or human", "robot check",
            "security check", "checking your browser", "pardon our interruption", "attention required! | cloudflare", "contenido bloqueado",
        ]
        if walls.contains(title.trimmingCharacters(in: .punctuationCharacters)) { return false }
        if title.range(of: "&[a-z][a-z0-9]*;", options: .regularExpression) != nil { return false }
        let isInnerPage = url.path.count > 1 || url.query() != nil
        let site = (url.host() ?? "").lowercased().split(separator: ".").map(String.init)
        return !(isInnerPage && site.contains(title))
    }

    // MARK: - Strategies

    /// The title, and the address where its redirects end: short links end in the real one.
    private static func tryDirect(_ url: URL) async -> (title: String?, landed: URL) {
        var request = URLRequest(url: url, timeoutInterval: timeout)
        request.setValue("Mozilla/5.0 (compatible; warket/1.0)", forHTTPHeaderField: "User-Agent")
        request.setValue("text/html,*/*;q=0.8", forHTTPHeaderField: "Accept")
        guard let (bytes, response) = try? await URLSession.shared.bytes(for: request) else { return (nil, url) }
        let landed = response.url ?? url
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            bytes.task.cancel()
            return (nil, landed)
        }
        let type = response.mimeType ?? "text/html"
        if type.contains("html") {
            // The previews know the encodings that aren't UTF-8.
            let html = (try? await read(bytes)).flatMap { String(data: $0, encoding: .utf8) }
            return (html.flatMap(extractTitle), landed)
        }
        let name = response.suggestedFilename.map(clean)
        guard type == "application/pdf", response.expectedContentLength < heaviest else {
            bytes.task.cancel() // its name is known already
            return (name, landed)
        }
        return ((try? await read(bytes)).flatMap(titleInside) ?? name, landed)
    }

    private static func read(_ bytes: URLSession.AsyncBytes) async throws -> Data {
        var data = Data()
        for try await byte in bytes {
            data.append(byte)
            if data.count == heaviest {
                bytes.task.cancel()
                break
            }
        }
        return data
    }

    /// X and Reddit have an address of their own that says what a post is (oEmbed).
    private static func postService(for url: URL) -> String? {
        let host = "." + (url.host()?.lowercased() ?? "")
        if host.hasSuffix(".x.com") || host.hasSuffix(".twitter.com") { return "https://publish.x.com/oembed?omit_script=1&url=" }
        return host.hasSuffix(".reddit.com") ? "https://www.reddit.com/oembed?url=" : nil
    }

    private struct Post: Decodable {
        let title, author_name, html: String?
    }

    private static func tryPost(_ url: URL) async -> String? {
        guard
            let service = postService(for: url),
            let encoded = url.absoluteString.addingPercentEncoding(withAllowedCharacters: .alphanumerics),
            let endpoint = URL(string: service + encoded),
            let (data, _) = try? await URLSession.shared.data(for: URLRequest(url: endpoint, timeoutInterval: timeout)),
            let post = try? JSONDecoder().decode(Post.self, from: data)
        else { return nil }
        if let title = post.title, !title.isEmpty { return clean(decodeEntities(title)) }
        // X has no titles: it's who wrote it and what it says, without its links.
        guard let author = post.author_name, let raw = firstGroup(in: post.html ?? "", pattern: "<p[^>]*>([\\s\\S]*?)</p>") else { return nil }
        let text = raw.replacingOccurrences(of: "<br>", with: " ")
            .replacingOccurrences(of: "<a [^>]*>(https://t\\.co|pic\\.)[^<]*</a>|<[^>]+>", with: "", options: .regularExpression)
        let said = decodeEntities(text).trimmingCharacters(in: .whitespacesAndNewlines)
        return clean(said.isEmpty ? "\(author) on X" : "\(author) on X: \(said)")
    }

    @MainActor
    private static func tryPreview(_ url: URL) async -> String? {
        let provider = LPMetadataProvider()
        provider.timeout = timeout
        provider.shouldFetchSubresources = false // no pictures
        return await withTaskCancellationHandler {
            guard let title = try? await provider.startFetchingMetadata(for: url).title else { return nil }
            let cleaned = clean(title)
            return cleaned.isEmpty ? nil : cleaned
        } onCancel: {
            Task { @MainActor in provider.cancel() }
        }
    }

    // MARK: - Parsing (mirrors fetchTitle.ts)

    static func extractTitle(from html: String) -> String? {
        if let og = meta(html, attr: "property", value: "og:title") { return og }
        if let tw = meta(html, attr: "name", value: "twitter:title") { return tw }
        if let tw = meta(html, attr: "property", value: "twitter:title") { return tw }
        if let mt = meta(html, attr: "name", value: "title") { return mt }
        // Only in the head: the drawings in the body have titles of their own («Menu», «Close»).
        let head = html.range(of: "<body", options: .caseInsensitive).map { String(html[..<$0.lowerBound]) } ?? html
        if let raw = firstGroup(in: head, pattern: "<title[^>]*>([\\s\\S]*?)</title>") {
            let cleaned = clean(decodeEntities(raw))
            if !cleaned.isEmpty { return cleaned }
        }
        return nil
    }

    /// Extract a meta tag's content by property/name, handling either attribute order.
    private static func meta(_ html: String, attr: String, value: String) -> String? {
        let escaped = NSRegularExpression.escapedPattern(for: value)
        let name = "\(attr)\\s*=\\s*[\"']\(escaped)[\"']"
        // The text ends at the quote it started with, so «Nestlé's best year» isn't cut at the apostrophe.
        for quote in ["\"", "'"] {
            let content = "content\\s*=\\s*\(quote)([^\(quote)]+)\(quote)"
            for pattern in ["<meta\\s+[^>]*?\(name)[^>]*?\\s\(content)", "<meta\\s+(?:[^>]*?\\s)?\(content)[^>]*?\(name)"] {
                guard let found = firstGroup(in: html, pattern: pattern) else { continue }
                let title = clean(decodeEntities(found))
                if !title.isEmpty { return title }
            }
        }
        return nil
    }

    /// The title a PDF carries, unless it's only what the program that made it left there
    /// («printmgr file», «Microsoft Word - Q4.docx»): its name says more.
    private static func titleInside(_ data: Data) -> String? {
        guard let raw = PDFDocument(data: data)?.documentAttributes?[PDFDocumentAttribute.titleAttribute] as? String else { return nil }
        let title = clean(raw)
        let leftovers = "^(microsoft (word|powerpoint|excel)|powerpoint presentation|printmgr|untitled|slide \\d)|\\.(docx?|pptx?|xlsx?|indd|qx[dp]|tex|dvi|pdf)$|^\\S*$"
        return title.range(of: leftovers, options: [.regularExpression, .caseInsensitive]) == nil ? title : nil
    }

    private static func firstGroup(in text: String, pattern: String) -> String? {
        guard let re = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else { return nil }
        let range = NSRange(text.startIndex..., in: text)
        guard
            let match = re.firstMatch(in: text, range: range),
            match.numberOfRanges > 1,
            let r = Range(match.range(at: 1), in: text)
        else { return nil }
        return String(text[r]).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // MARK: - Helpers

    private static func normalized(_ raw: String) -> URL? {
        var s = raw.trimmingCharacters(in: .whitespaces)
        guard !s.isEmpty else { return nil }
        if !s.contains("://") { s = "https://" + s }
        return URL(string: s)
    }

    private static func clean(_ raw: String) -> String {
        let title = raw.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return title.count > limit ? title.prefix(limit - 1) + "…" : title
    }

    /// Decode common HTML entities (named + numeric) — lighter than NSAttributedString.
    private static func decodeEntities(_ text: String) -> String {
        guard text.contains("&") else { return text }
        var result = text
        let named: KeyValuePairs = [ // in this order, always
            "&amp;": "&", "&lt;": "<", "&gt;": ">", "&quot;": "\"",
            "&#39;": "'", "&#x27;": "'", "&apos;": "'", "&nbsp;": " ",
            "&mdash;": "—", "&ndash;": "–", "&hellip;": "…",
        ]
        for (entity, char) in named { result = result.replacingOccurrences(of: entity, with: char) }
        result = decodeNumeric(result, pattern: "&#([0-9]+);", radix: 10)
        result = decodeNumeric(result, pattern: "&#[xX]([0-9a-fA-F]+);", radix: 16)
        return result
    }

    private static func decodeNumeric(_ text: String, pattern: String, radix: Int) -> String {
        guard let re = try? NSRegularExpression(pattern: pattern) else { return text }
        let mutable = NSMutableString(string: text)
        let nsText = text as NSString
        for match in re.matches(in: text, range: NSRange(location: 0, length: mutable.length)).reversed() {
            guard match.numberOfRanges > 1 else { continue }
            let code = nsText.substring(with: match.range(at: 1))
            guard let value = UInt32(code, radix: radix), let scalar = Unicode.Scalar(value) else { continue }
            mutable.replaceCharacters(in: match.range(at: 0), with: String(scalar))
        }
        return mutable as String
    }
}
