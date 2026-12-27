#if APP_SANDBOX
import LinkPresentation
import SwiftUI
import UIKit

// The internet, with Apple's names: nothing here goes out. The warket server is
// `SandboxServer`, and there are a few invented pages and pictures.

final class URLSessionConfiguration {
    static var ephemeral: URLSessionConfiguration { URLSessionConfiguration() }
    var urlCache: URLCache?
    var requestCachePolicy = URLRequest.CachePolicy.useProtocolCachePolicy
    var timeoutIntervalForRequest: TimeInterval = 60
}

final class URLSession: Sendable {
    static let shared = URLSession()
    init(configuration: URLSessionConfiguration = .ephemeral) {}

    func data(for request: URLRequest) async throws -> (Data, URLResponse) {
        guard let asked = request.url else { throw URLError(.badURL) }
        let url = SandboxPages.landing(of: asked)
        let (net, delay) = await (SandboxWorld.net, SandboxWorld.delay(for: url))
        // Like the real one, a call that's cancelled says so in its own way.
        do { try await Task.sleep(for: .seconds(delay)) } catch { throw URLError(.cancelled) }
        if net == .offline { throw URLError(.notConnectedToInternet) }

        let status: Int, data: Data
        if url.path.hasPrefix("/v1/") {
            if net == .readOnlyNet, request.httpMethod != "GET" { throw URLError(.networkConnectionLost) }
            (status, data) = await SandboxServer.answer(request)
        } else {
            (status, data) = SandboxPages.answer(url)
        }
        let type = url.pathExtension == "pdf" ? ["Content-Type": "application/pdf"] : nil
        guard let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: type) else { throw URLError(.badServerResponse) }
        return (data, response)
    }

    /// The same, to be read little by little.
    func bytes(for request: URLRequest) async throws -> (AsyncBytes, URLResponse) {
        let (data, response) = try await data(for: request)
        return (AsyncBytes(data: data), response)
    }

    struct AsyncBytes: AsyncSequence, Sendable {
        struct Download: Sendable { func cancel() {} }
        struct Iterator: AsyncIteratorProtocol {
            var rest: Data.Iterator
            mutating func next() async throws -> UInt8? { rest.next() }
        }

        let data: Data
        let task = Download()
        func makeAsyncIterator() -> Iterator { Iterator(rest: data.makeIterator()) }
    }
}

enum SandboxPages {
    /// Where a short link ends.
    static func landing(of url: URL) -> URL {
        url.host() == "redd.it" ? URL(string: "https://www.reddit.com/comments\(url.path)") ?? url : url
    }

    /// The pages that only show their title when they're opened for real.
    static func preview(of url: URL) -> String? { url.host() == "app.example.com" ? "A page made of scripts" : nil }

    static func answer(_ url: URL) -> (Int, Data) {
        switch url.host() ?? "" {
        case "news.example.com":
            return (200, Data("<html><head><title>Plain title</title><meta property=\"og:title\" content=\"Markets &amp; coffee\"></head></html>".utf8))
        // No title of its own, only a drawing's.
        case "app.example.com": return (200, Data("<html><head></head><body><svg><title>Menu</title></svg></body></html>".utf8))
        // X and Reddit only say their name, and have an address that says what a post is.
        case "x.com": return (200, Data("<html><head><title>X</title></head></html>".utf8))
        case "publish.x.com" where url.absoluteString.contains("status"):
            return (200, Data(#"{"author_name":"Ana","html":"<blockquote><p lang=\"en\">Buying <a href=\"https://x.com/hashtag/gold\">#gold</a> &amp; waiting<br>Not advice <a href=\"https://t.co/a\">pic.twitter.com/a</a></p>&mdash; Ana</blockquote>"}"#.utf8))
        case "www.reddit.com" where url.path == "/oembed" && url.absoluteString.contains("comments"):
            return (200, Data(#"{"title":"Is it too late to buy?","author_name":"ana","html":""}"#.utf8))
        case "www.reddit.com": return (200, Data("<html><head><title>Reddit - The heart of the internet</title></head></html>".utf8))
        // One with its title, and one with what the printers leave in the annual reports.
        case "papers.example.com": return (200, pdf(titled: url.path == "/2026.pdf" ? "Acme annual report 2026" : "printmgr file"))
        case "quotes.example.com": return (200, Data("<html><head><meta property=\"og:title\" content=\"Nestlé's best year\"></head></html>".utf8))
        // Only its own name on an inner page, and a page that wants proof of being a person.
        case "forum.example.com": return (200, Data("<html><head><title>Forum</title></head></html>".utf8))
        case "wall.example.com": return (200, Data("<html><head><title>Just a moment...</title></head></html>".utf8))
        default: return (404, Data())
        }
    }

    private static func pdf(titled title: String) -> Data {
        let format = UIGraphicsPDFRendererFormat()
        format.documentInfo = [kCGPDFContextTitle as String: title]
        return UIGraphicsPDFRenderer(bounds: CGRect(x: 0, y: 0, width: 200, height: 200), format: format).pdfData { $0.beginPage() }
    }
}

/// iOS's link previews, which open the page for real.
@MainActor
final class LPMetadataProvider {
    var timeout: TimeInterval = 30
    var shouldFetchSubresources = true

    func startFetchingMetadata(for url: URL) async throws -> LPLinkMetadata {
        do { try await Task.sleep(for: .seconds(SandboxWorld.delay(for: url))) } catch { throw LPError(.metadataFetchCancelled) }
        guard SandboxWorld.net != .offline, let title = SandboxPages.preview(of: url) else { throw LPError(.metadataFetchFailed) }
        let metadata = LPLinkMetadata()
        metadata.title = title
        return metadata
    }

    func cancel() {}
}

// MARK: - Pictures

enum AsyncImagePhase {
    case empty, success(Image), failure(any Error)
    var image: Image? { if case .success(let image) = self { image } else { nil } }
}

/// Draws a picture for each address: a colour and a letter, never plain. The ones of
/// «broken.example.com» never load.
struct AsyncImage<Content: View>: View {
    private let url: URL?
    private let content: (AsyncImagePhase) -> Content
    @State private var phase = AsyncImagePhase.empty

    init(url: URL?, @ViewBuilder content: @escaping (AsyncImagePhase) -> Content) {
        self.url = url
        self.content = content
    }

    var body: some View {
        content(phase).task(id: url) {
            guard let url else { return }
            do { try await Task.sleep(for: .seconds(SandboxWorld.isSlow ? 3 : 0.15)) } catch { return }
            if SandboxWorld.net == .offline || url.host() == "broken.example.com" || !url.isWebLink {
                phase = .failure(URLError(.cannotConnectToHost))
            } else {
                phase = .success(Image(uiImage: SandboxPicture.draw(url)))
            }
        }
    }
}

@MainActor
enum SandboxPicture {
    static func draw(_ url: URL) -> UIImage {
        if let real = SandboxStore.picture(for: url) { return real }
        let name = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first { $0.name == "domain" }?.value ?? url.lastPathComponent
        let hue = CGFloat(name.unicodeScalars.reduce(0) { ($0 * 31 + Int($1.value)) % 360 }) / 360
        let size = CGSize(width: 240, height: 240)
        return UIGraphicsImageRenderer(size: size).image { context in
            UIColor(hue: hue, saturation: 0.55, brightness: 0.75, alpha: 1).setFill()
            context.fill(CGRect(origin: .zero, size: size))
            UIColor(hue: hue, saturation: 0.3, brightness: 0.95, alpha: 1).setFill()
            context.cgContext.fillEllipse(in: CGRect(x: 40, y: 40, width: 160, height: 160))
            let letter = NSAttributedString(string: String(name.prefix(1)).uppercased(), attributes: [.font: UIFont.boldSystemFont(ofSize: 110), .foregroundColor: UIColor.black])
            letter.draw(at: CGPoint(x: 120 - letter.size().width / 2, y: 120 - letter.size().height / 2))
        }
    }
}

// MARK: - Opening links

/// What a tap on a link would open is written down, and nothing opens.
struct OpenURLAction {
    enum Result {
        case handled, discarded, systemAction
        static func systemAction(prefersInApp: Bool) -> Result { .systemAction }
    }

    private let handler: @MainActor (URL) -> Result
    init(handler: @escaping @MainActor (URL) -> Result) { self.handler = handler }

    @MainActor
    @discardableResult
    func open(_ url: URL) -> Result {
        let result = handler(url)
        switch result {
        case .systemAction: SandboxWorld.report.opened.append(url.absoluteString)
        case .discarded: SandboxWorld.report.refused.append(url.absoluteString)
        case .handled: break
        }
        return result
    }

    @MainActor func callAsFunction(_ url: URL) { open(url) }
    @MainActor func callAsFunction(_ url: URL, prefersInApp: Bool) { open(url) }
}

extension EnvironmentValues {
    /// Links inside a text go through SwiftUI's own one, so it's given one that ends here.
    var openURL: OpenURLAction {
        get { OpenURLAction { _ in .systemAction } }
        set {
            self.SwiftUI::openURL = SwiftUI.OpenURLAction { url in
                if case .discarded = MainActor.assumeIsolated({ newValue.open(url) }) { .discarded } else { .handled }
            }
        }
    }
}
#endif
