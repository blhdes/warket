import UIKit

extension NSAttributedString.Key {
    static let noteKind = NSAttributedString.Key("warket.noteKind")
    static let noteStyle = NSAttributedString.Key("warket.noteStyle")
    /// Not iOS's `link`: it opens the address when it's touched, also in a text that's being edited.
    static let noteLink = NSAttributedString.Key("warket.noteLink")
}

/// How each part of a note looks while it's written: the same text styles as `MarkdownText`, so it
/// doesn't change when it's saved.
struct NoteLook {
    let traits: UITraitCollection

    // One of each for all the lines: iOS numbers together the ones that share it.
    private static let bullets = NSTextList(markerFormat: .disc, options: 0)
    private static let numbers = NSTextList(markerFormat: NSTextList.MarkerFormat("{decimal}."), options: 0)

    func attributes(_ kind: NoteKind, _ style: NoteStyle, _ link: URL? = nil) -> [NSAttributedString.Key: Any] {
        let paragraph = NSMutableParagraphStyle()
        paragraph.paragraphSpacing = kind == .code ? 0 : 6
        if kind == .bullet { paragraph.textLists = [Self.bullets] }
        if kind == .number { paragraph.textLists = [Self.numbers] }

        var look: [NSAttributedString.Key: Any] = [
            .noteKind: kind.rawValue, .noteStyle: style.rawValue, .paragraphStyle: paragraph, .font: font(kind, style),
            .foregroundColor: kind == .quote ? UIColor.secondaryLabel : .label,
        ]
        if let link { look[.noteLink] = link; look[.foregroundColor] = UIColor.tintColor }
        if style.contains(.strike) { look[.strikethroughStyle] = NSUnderlineStyle.single.rawValue }
        if style.contains(.code) || kind == .code { look[.backgroundColor] = UIColor.tertiarySystemFill }
        return look
    }

    func text(_ line: NoteLine) -> NSAttributedString {
        let text = NSMutableAttributedString()
        for run in line.runs { text.append(NSAttributedString(string: run.text, attributes: attributes(line.kind, run.style, run.link))) }
        text.append(NSAttributedString(string: "\n", attributes: attributes(line.kind, [])))
        return text
    }

    private func font(_ kind: NoteKind, _ style: NoteStyle) -> UIFont {
        let textStyle: UIFont.TextStyle = switch kind {
        case .title1: .title2
        case .title2: .title3
        case .title3: .headline
        case .title4, .title5, .title6: .subheadline
        case .code: .callout
        default: .body
        }
        var font = UIFont.preferredFont(forTextStyle: textStyle, compatibleWith: traits).fontDescriptor
        var added: UIFontDescriptor.SymbolicTraits = []
        if style.contains(.bold) || kind.titleLevel != nil { added.insert(.traitBold) }
        if style.contains(.italic) || kind == .quote { added.insert(.traitItalic) }
        if style.contains(.code) || kind == .code { font = font.withDesign(.monospaced) ?? font }
        font = font.withSymbolicTraits(font.symbolicTraits.union(added)) ?? font
        return UIFont(descriptor: font, size: 0)
    }
}
