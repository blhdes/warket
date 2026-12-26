import Foundation

/// What a line of a note is.
enum NoteKind: Int {
    case body = 0
    case title1 = 1, title2, title3, title4, title5, title6
    case bullet, number, quote, code

    /// 1 to 6 for a title, as many as its «#».
    var titleLevel: Int? { (1...6).contains(rawValue) ? rawValue : nil }
}

struct NoteStyle: OptionSet, Hashable {
    let rawValue: Int
    static let bold = NoteStyle(rawValue: 1)
    static let italic = NoteStyle(rawValue: 2)
    static let strike = NoteStyle(rawValue: 4)
    static let code = NoteStyle(rawValue: 8)
}

struct NoteRun: Hashable {
    var text: String
    var style: NoteStyle = []
    var link: URL?
}

/// One line of a note as the editor shows it. A break inside a paragraph is a `NoteLine.softBreak`.
struct NoteLine: Hashable {
    static let softBreak = "\u{2028}"

    var kind: NoteKind
    var runs: [NoteRun]

    /// Neighbours that look the same become one run, so equal lines compare equal.
    init(_ kind: NoteKind, _ runs: [NoteRun] = []) {
        self.kind = kind
        self.runs = runs.reduce(into: []) { merged, run in
            if run.text.isEmpty { return }
            if let last = merged.last, last.style == run.style, last.link == run.link {
                merged[merged.count - 1].text += run.text
            } else {
                merged.append(run)
            }
        }
    }

    var text: String { runs.map(\.text).joined() }
    var isBlank: Bool { text.allSatisfy(\.isWhitespace) }
}

/// Markdown to the lines the notes editor shows, and back. Notes are always stored as Markdown:
/// the web app and exported files read the same text.
@MainActor
enum NoteFormat {
    // MARK: - Reading

    /// Nil when there's something the editor has no line for (a horizontal rule).
    static func lines(from markdown: String) -> [NoteLine]? {
        var lines: [NoteLine] = []
        for block in MarkdownParser.parse(markdown.replacingOccurrences(of: "\r\n", with: "\n")) {
            switch block {
            case .heading(let level, let text): lines.append(NoteLine(NoteKind(rawValue: level) ?? .title6, runs(text)))
            case .paragraph(let text): lines.append(NoteLine(.body, runs(text)))
            case .bullet(let items): lines += items.map { NoteLine(.bullet, runs($0)) }
            case .ordered(let items): lines += items.map { NoteLine(.number, runs($0)) }
            case .quote(let text): lines += text.components(separatedBy: "\n").map { NoteLine(.quote, runs($0)) }
            case .code(let text): lines += text.components(separatedBy: "\n").map { NoteLine(.code, [NoteRun(text: $0)]) }
            case .rule: return nil
            }
        }
        return lines
    }

    /// Whether the editor can hold a note and give it back as it was. A table, a list inside another
    /// or an image can't: that note is edited as plain Markdown.
    static func canEdit(_ markdown: String) -> Bool {
        guard let lines = lines(from: markdown), !hasTable(markdown) else { return false }
        return essence(of: markdown) == essence(of: self.markdown(from: lines))
    }

    /// Text that arrives in one go (a paste, dictation) as lines, or nil when it has no format of its
    /// own and can go in as it is.
    static func pasted(_ text: String) -> [NoteLine]? {
        let plain = text.components(separatedBy: .newlines).map { NoteLine(.body, [NoteRun(text: $0)]) }
        let read = (hasTable(text) ? nil : lines(from: text)) ?? plain
        let lines = read.flatMap { split($0) }
        if lines.isEmpty { return nil }
        if lines.count == 1, lines[0].kind == .body, lines[0].runs.count == 1, lines[0].runs[0] == NoteRun(text: lines[0].text) { return nil }
        return lines
    }

    private static let marks = Set(#"\`*_~[]<&:@"#.utf8)

    /// The same reading `MarkdownText` does, so the editor and the page agree.
    private static func runs(_ text: String) -> [NoteRun] {
        // Most lines are only words, and reading them as Markdown is slow.
        if !text.utf8.contains(where: marks.contains), !text.contains("www.") {
            return [NoteRun(text: text.replacingOccurrences(of: "\n", with: NoteLine.softBreak))]
        }
        let options = AttributedString.MarkdownParsingOptions(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        guard let read = try? AttributedString(markdown: text, options: options) else { return [NoteRun(text: text)] }
        return read.runs.map { run in
            let words = String(read[run.range].characters)
            let intent = run.inlinePresentationIntent ?? []
            var style: NoteStyle = []
            if intent.contains(.stronglyEmphasized) { style.insert(.bold) }
            if intent.contains(.emphasized) { style.insert(.italic) }
            if intent.contains(.strikethrough) { style.insert(.strike) }
            if intent.contains(.code) { style.insert(.code) }
            // An address on its own is a link because of what it says. Kept as text, editing it can't
            // leave it pointing at the old one.
            let link = run.link.flatMap { [words, "http://" + words, "mailto:" + words].contains($0.absoluteString) || $0 == URL(string: words) ? nil : $0 }
            return NoteRun(text: words.replacingOccurrences(of: "\n", with: NoteLine.softBreak), style: style, link: link)
        }
    }

    // MARK: - Writing

    static func markdown(from lines: [NoteLine]) -> String {
        var blocks: [(kind: NoteKind, lines: [String])] = []
        var used: (tidy: [NoteLine: [NoteLine]], text: [Written: String]) = ([:], [:])
        defer { known = used }
        for line in lines.flatMap({ line in
            let parts = known.tidy[line] ?? tidy(line)
            used.tidy[line] = parts
            return parts
        }) {
            // Titles and paragraphs go apart; the rest go together with the ones before.
            let joins = blocks.last?.kind == line.kind && line.kind != .body && line.kind.titleLevel == nil
            // Blank lines only count inside code, or between the lines of a quote.
            if line.isBlank, line.kind != .code, line.kind != .quote || !joins { continue }
            if !joins { blocks.append((line.kind, [])) }
            let place = Written(line: line, number: line.kind == .number ? blocks[blocks.count - 1].lines.count + 1 : 0)
            let text = known.text[place] ?? written(line, number: place.number)
            used.text[place] = text
            blocks[blocks.count - 1].lines.append(text)
        }
        return blocks.map { block in
            var lines = block.lines
            if block.kind == .quote { while lines.last == ">" { lines.removeLast() } }
            if block.kind == .code { lines = ["```"] + lines + ["```"] }
            return lines.joined(separator: "\n")
        }.joined(separator: "\n\n")
    }

    /// How hard a line is written: the plainest way that reads back the same is the one that's saved.
    private struct Way {
        let escaped: String
        var italic = "*"
        /// Letters touching a mark go as their number: `**Yes.**no` isn't bold, `**Yes.**&#110;o` is.
        var coversLetters = false
        /// An address is left alone: escaped, it can stop being a link.
        var sparesAddresses = true

        static let all: [Way] = [("", true), (#"\`*_~[]<"#, true), (#"\`*_~[]<>&!"#, true), (#"\`*_~[]<>&!"#, false)].flatMap { escaped, spares in
            [("*", false), ("_", false), ("*", true), ("_", true)].map {
                Way(escaped: escaped, italic: $0.0, coversLetters: $0.1, sparesAddresses: spares)
            }
        }
    }

    private struct Written: Hashable {
        let line: NoteLine, number: Int
    }

    /// The lines of the last note written, so that only the one being typed is worked out again.
    private static var known: (tidy: [NoteLine: [NoteLine]], text: [Written: String]) = ([:], [:])

    private static func written(_ line: NoteLine, number: Int) -> String {
        let prefix = switch line.kind {
        case .body, .code: ""
        case .bullet: "- "
        case .number: "\(number). "
        case .quote: "> "
        default: String(repeating: "#", count: line.kind.titleLevel ?? 1) + " "
        }
        if line.kind == .code { return line.text }
        if line.isBlank { return prefix.trimmingCharacters(in: .whitespaces) }
        for line in [line, NoteLine(line.kind, [NoteRun(text: line.text)])] {
            for way in Way.all {
                let text = prefix + written(line.runs, way)
                if lines(from: text)?.flatMap({ tidy($0) }) == [line] { return text }
            }
        }
        return prefix + line.text
    }

    private enum Mark: Hashable {
        case bold, italic, strike, link(URL)
    }

    private static func written(_ runs: [NoteRun], _ way: Way) -> String {
        let wanted = runs.map { run in
            var marks: Set<Mark> = []
            if let link = run.link { marks.insert(.link(link)) }
            if run.style.contains(.bold) { marks.insert(.bold) }
            if run.style.contains(.italic) { marks.insert(.italic) }
            if run.style.contains(.strike) { marks.insert(.strike) }
            return marks
        }
        func edge(_ mark: Mark, opens: Bool) -> String {
            switch mark {
            case .bold: "**"
            case .italic: way.italic
            case .strike: "~~"
            case .link(let url): opens ? "[" : "](\(way.escaped.isEmpty ? url.absoluteString : "<\(url.absoluteString)>"))"
            }
        }
        /// How many runs in a row have a mark: the longest one opens first.
        func reach(_ mark: Mark, from index: Int) -> Int { wanted[index...].prefix { $0.contains(mark) }.count }

        var open: [Mark] = []
        var text = ""
        for (index, run) in runs.enumerated() {
            while !open.allSatisfy(wanted[index].contains) { text += edge(open.removeLast(), opens: false) }
            let missing = wanted[index].subtracting(open).sorted {
                let (one, other) = (reach($0, from: index), reach($1, from: index))
                return one == other ? "\($0)" < "\($1)" : one > other
            }
            for mark in missing { text += edge(mark, opens: true); open.append(mark) }
            text += run.style.contains(.code) ? code(run.text) : words(run.text, way, isFirst: index == 0, isLast: index == runs.count - 1)
        }
        while let mark = open.popLast() { text += edge(mark, opens: false) }

        text = text.replacingOccurrences(of: NoteLine.softBreak, with: "\n")
        if way.escaped.isEmpty { return text }
        // What would make a line something else at its start: «- », «# », «1. »…
        return text.replacing(#/(?m)^(\d*)([-+>#=|.)])/#) { found in
            let isNumber = !found.output.1.isEmpty
            return isNumber == ".)".contains(found.output.2) ? "\(found.output.1)\\\(found.output.2)" : String(found.output.0)
        }
    }

    private static func code(_ text: String) -> String {
        var fence = "`"
        while text.contains(fence) { fence += "`" }
        let gap = text.hasPrefix("`") || text.hasSuffix("`") ? " " : ""
        return fence + gap + text + gap + fence
    }

    private static func words(_ text: String, _ way: Way, isFirst: Bool, isLast: Bool) -> String {
        var written = ""
        var rest = text[...]
        while way.sparesAddresses, let address = rest.firstMatch(of: #/https?:\/\/\S+/#) {
            written += escape(rest[..<address.range.lowerBound], way) + address.output
            rest = rest[address.range.upperBound...]
        }
        written += escape(rest, way)
        guard way.coversLetters else { return written }
        func covered(_ letter: Character) -> String { letter.unicodeScalars.map { "&#\($0.value);" }.joined() }
        if !isLast, let last = written.last, last.isLetter || last.isNumber { written = written.dropLast() + covered(last) }
        if !isFirst, let first = written.first, first.isLetter || first.isNumber { written = covered(first) + written.dropFirst() }
        return written
    }

    private static func escape(_ text: Substring, _ way: Way) -> String {
        text.reduce(into: "") { $0 += way.escaped.contains($1) ? "\\\($1)" : String($1) }
    }

    // MARK: - Tidying

    /// Only a paragraph can hold a break: in anything else each part is a line of its own.
    static func split(_ line: NoteLine) -> [NoteLine] {
        var parts: [[NoteRun]] = [[]]
        for run in line.runs {
            for (index, text) in run.text.components(separatedBy: NoteLine.softBreak).enumerated() {
                if index > 0 { parts.append([]) }
                parts[parts.count - 1].append(NoteRun(text: text, style: run.style, link: run.link))
            }
        }
        return parts.map { NoteLine(line.kind, $0) }
    }

    /// A line as Markdown can say it: no spaces at its ends, nor at the ends of what's bold.
    private static func tidy(_ line: NoteLine) -> [NoteLine] {
        if line.kind == .code { return [line] }
        let parts = split(line).map { trimmed($0) }
        guard line.kind == .body else { return parts }
        let runs = parts.filter { !$0.isBlank }.map(\.runs).joined(separator: [NoteRun(text: NoteLine.softBreak)])
        return [trimmed(NoteLine(.body, Array(runs)), joinsBreaks: true)]
    }

    private static func trimmed(_ line: NoteLine, joinsBreaks: Bool = false) -> NoteLine {
        if line.runs.count == 1, line.runs[0].style.isEmpty, line.runs[0].link == nil {
            return NoteLine(line.kind, [NoteRun(text: line.text.trimmingCharacters(in: .whitespacesAndNewlines))])
        }
        var letters = line.runs.flatMap { run in run.text.map { (text: $0, style: run.style, link: run.link) } }
        while letters.last?.text.isWhitespace == true { letters.removeLast() }
        letters = Array(letters.drop { $0.text.isWhitespace })

        /// Takes a mark away from the spaces at both ends of each stretch that has it.
        func trim(_ has: (Int) -> Bool, _ clear: (Int) -> Void) {
            for order in [Array(letters.indices), letters.indices.reversed()] {
                var isInside = false
                for index in order {
                    if !has(index) { isInside = false } else if isInside { continue } else if letters[index].text.isWhitespace { clear(index) } else { isInside = true }
                }
            }
        }
        // Between two lines of a paragraph, a break has the mark both sides share.
        if joinsBreaks {
            for index in letters.indices.dropFirst().dropLast() where String(letters[index].text) == NoteLine.softBreak {
                let (before, after) = (letters[index - 1], letters[index + 1])
                letters[index].style = before.style.intersection(after.style).subtracting(.code)
                letters[index].link = before.link == after.link ? before.link : nil
            }
        }
        for style in [NoteStyle.bold, .italic, .strike, .code] {
            trim({ letters[$0].style.contains(style) }, { letters[$0].style.remove(style) })
        }
        for link in Set(letters.compactMap(\.link)) { trim({ letters[$0].link == link }, { letters[$0].link = nil }) }
        return NoteLine(line.kind, letters.map { NoteRun(text: String($0.text), style: $0.style, link: $0.link) })
    }

    // MARK: - Comparing

    private static func hasTable(_ markdown: String) -> Bool {
        markdown.contains(#/(?m)^[ \t]*\|?[ \t]*:?-+:?[ \t]*(\|[ \t]*:?-+:?[ \t]*)+\|?[ \t]*$|^[ \t]*\|[ \t]*:?-+:?[ \t]*\|[ \t]*$/#)
    }

    /// A note without what can be written in two ways and means the same, such as «*» and «-» in a list.
    private static func essence(of markdown: String) -> [String] {
        var kept: [String] = []
        var isCode = false
        var number: Int?
        var hadGap = false
        for raw in markdown.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: "\n") {
            if raw.trimmingCharacters(in: .whitespaces).hasPrefix("```") {
                isCode.toggle()
                kept.append(raw)
                (number, hadGap) = (nil, false)
                continue
            }
            if isCode { kept.append(raw); continue }
            var line = raw
            while let last = line.last, last == " " || last == "\t" { line.removeLast() }
            guard let first = line.first else { hadGap = true; continue }
            // One stray space means nothing. More can be a list inside another.
            if first == " " { line.removeFirst() }
            if let mark = line.prefixMatch(of: #/(?:([-*+])|(#{1,6})|(\d+)\.)[ \t]+|>[ \t]*/#) {
                let rest = line[mark.range.upperBound...]
                if let digits = mark.output.3 { number = number.map { $0 + 1 } ?? Int(digits) } else { number = nil }
                line = (mark.output.1.map { _ in "- " } ?? mark.output.2.map { $0 + " " } ?? number.map { "\($0). " } ?? "> ") + rest
            } else {
                number = nil
            }
            // Two quotes one after another aren't one.
            if hadGap, line.hasPrefix(">"), kept.last?.hasPrefix(">") == true { kept.append("") }
            hadGap = false
            if line.contains("<http") { line = line.replacing(#/<(https?:\/\/[^>\s]+)>/#) { String($0.output.1) } }
            if line.contains("\\") { line = line.replacing(#/\\([!-\/:-@\[-`{-~])/#) { String($0.output.1) } }
            kept.append(line.replacingOccurrences(of: "_", with: "*"))
        }
        return kept
    }
}
