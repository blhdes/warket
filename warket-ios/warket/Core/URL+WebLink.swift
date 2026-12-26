import Foundation

extension URL {
    /// Only http and https open from vault content. Other schemes (`tel:`, `sms:`,
    /// other apps' links) could trigger actions the reader never meant to take.
    var isWebLink: Bool {
        ["http", "https"].contains(scheme?.lowercased() ?? "")
    }

    /// What someone wrote as a web address with a real host name, adding https:// if it's missing.
    /// Nil for the rest, so "hello" or "tel:123" can't become links.
    static func webLink(from text: String) -> URL? {
        let address = Resource.make(title: "", url: text).url
        guard !address.contains(where: \.isWhitespace),
              let url = URL(string: address), url.isWebLink,
              let host = url.host(), host.contains(".")
        else { return nil }
        return url
    }
}
