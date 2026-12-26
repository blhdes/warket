import UIKit

/// Where notes are written, with their format in sight.
///
/// Each character carries what it is (`noteKind`, `noteStyle`, `noteLink`), and its font, colour and
/// margins follow from that. Every line ends in a line break, the last one too: iOS only draws the
/// dot or the number of a line that has some character. That last break isn't part of the note, and
/// the cursor never goes past it.
final class NotesTextView: UITextView, UITextViewDelegate {
    /// The note changed.
    var onChange: ([NoteLine]) -> Void = { _ in }
    /// What the bar should show as on.
    var onSelection: (Set<NoteTool>) -> Void = { _ in }

    /// What the next character will be.
    private var typing: (kind: NoteKind, style: NoteStyle, link: URL?) = (.body, [], nil)
    /// The change iOS announced and hasn't made yet.
    private var announced: String?
    private let history = NoteHistory()

    override init(frame: CGRect, textContainer: NSTextContainer?) {
        super.init(frame: frame, textContainer: textContainer)
        backgroundColor = .clear
        textContainerInset = .zero
        self.textContainer.lineFragmentPadding = 0
        alwaysBounceVertical = false
        // Rewritten or predicted text would arrive with a format of its own.
        inlinePredictionType = .no
        allowedWritingToolsResultOptions = .plainText
        super.undoManager?.disableUndoRegistration()
        history.show = { [weak self] in self?.show($0) }
        delegate = self
        registerForTraitChanges([UITraitPreferredContentSizeCategory.self, UITraitLegibilityWeight.self]) { (view: NotesTextView, _) in
            view.paint(view.all)
            view.invalidateIntrinsicContentSize()
        }
        NotificationCenter.default.addObserver(self, selector: #selector(showCursor), name: UIResponder.keyboardDidShowNotification, object: nil)
        open([])
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("Not used from a storyboard") }

    /// iOS's own only knows about letters, and would bring them back without their format.
    override var undoManager: UndoManager? { history }

    // MARK: - The note

    /// Shows a note, forgetting the one before.
    func open(_ lines: [NoteLine]) {
        let start = NoteHistory.Moment(lines: lines.isEmpty ? [NoteLine(.body)] : lines, selection: NSRange(location: 0, length: 0))
        history.start(from: start)
        show(start)
    }

    private func show(_ moment: NoteHistory.Moment) {
        let text = NSMutableAttributedString()
        for line in moment.lines { text.append(look.text(line)) }
        change {
            textStorage.setAttributedString(text)
            let start = min(moment.selection.location, end)
            selectedRange = NSRange(location: start, length: min(NSMaxRange(moment.selection), end) - start)
        }
        refresh()
        onChange(moment.lines)
        invalidateIntrinsicContentSize()
    }

    var lines: [NoteLine] {
        paragraphs(in: all).map { range in
            var runs: [NoteRun] = []
            textStorage.enumerateAttributes(in: withoutBreak(range)) { found, part, _ in
                runs.append(NoteRun(text: words.substring(with: part), style: style(in: found), link: link(in: found)))
            }
            return NoteLine(kind(of: range), runs)
        }
    }

    /// Nothing written yet, not even a list to fill.
    var isBlank: Bool { textStorage.length <= 1 && typing.kind == .body }

    private var words: NSString { textStorage.mutableString }
    private var all: NSRange { NSRange(location: 0, length: textStorage.length) }
    /// Where the note ends: before the last line break.
    private var end: Int { max(0, textStorage.length - 1) }

    private func paragraphs(in range: NSRange) -> [NSRange] {
        var found: [NSRange] = []
        var next = words.paragraphRange(for: range).location
        repeat {
            let one = words.paragraphRange(for: NSRange(location: next, length: 0))
            if one.length == 0 { break }
            found.append(one)
            next = NSMaxRange(one)
        } while next < NSMaxRange(range)
        return found
    }

    private func paragraph(at location: Int) -> NSRange {
        words.paragraphRange(for: NSRange(location: min(location, end), length: 0))
    }

    private func withoutBreak(_ paragraph: NSRange) -> NSRange {
        NSRange(location: paragraph.location, length: max(0, paragraph.length - 1))
    }

    /// The first character with a kind decides: when two lines join, it's the upper one.
    private func kind(of paragraph: NSRange) -> NoteKind {
        var found: NoteKind?
        textStorage.enumerateAttribute(.noteKind, in: paragraph) { value, _, stop in
            guard let value = value as? Int else { return }
            found = NoteKind(rawValue: value)
            stop.pointee = true
        }
        return found ?? typing.kind
    }

    // What the keyboard writes can arrive without its marks: then it's what was going to be written.
    private func style(in attributes: [NSAttributedString.Key: Any]) -> NoteStyle {
        NoteStyle(rawValue: attributes[.noteStyle] as? Int ?? typing.style.rawValue)
    }

    private func link(in attributes: [NSAttributedString.Key: Any]) -> URL? {
        attributes[.noteStyle] == nil ? typing.link : attributes[.noteLink] as? URL
    }

    // MARK: - How it looks

    private var look: NoteLook { NoteLook(traits: traitCollection) }

    /// Gives every line in the range the look of what it is, or of `kind`.
    private func paint(_ range: NSRange, as kind: NoteKind? = nil) {
        textStorage.beginEditing()
        for paragraph in paragraphs(in: range) {
            let kind = kind ?? self.kind(of: paragraph)
            var parts: [(NSRange, [NSAttributedString.Key: Any])] = []
            textStorage.enumerateAttributes(in: paragraph) { found, part, _ in
                parts.append((part, look.attributes(kind, style(in: found), link(in: found))))
            }
            for (part, look) in parts { textStorage.setAttributes(look, range: part) }
        }
        textStorage.endEditing()
    }

    // MARK: - Changes

    /// Changes made here and not by the keyboard, which has to be told.
    private func change(_ body: () -> Void) {
        inputDelegate?.textWillChange(self)
        body()
        inputDelegate?.textDidChange(self)
    }

    /// Puts right what came in without a format, and the lines that joined.
    private func mend() {
        if textStorage.length == 0 || !words.hasSuffix("\n") {
            textStorage.append(NSAttributedString(string: "\n", attributes: look.attributes(typing.kind, [])))
        }
        for paragraph in paragraphs(in: all) {
            let kind = kind(of: paragraph)
            var isRight = true
            textStorage.enumerateAttributes(in: paragraph) { found, _, stop in
                if found[.noteKind] as? Int == kind.rawValue, found[.noteStyle] != nil { return }
                isRight = false
                stop.pointee = true
            }
            if !isRight { paint(paragraph, as: kind) }
        }
    }

    /// After every change: tells the editor, and remembers it to undo it.
    private func settle(isTyping: Bool = false) {
        refresh()
        let now = NoteHistory.Moment(lines: lines, selection: selectedRange)
        if history.add(now, isTyping: isTyping) { onChange(now.lines) }
        invalidateIntrinsicContentSize()
    }

    /// The cursor moved: what's written next follows what it touches.
    private func refresh() {
        if NSMaxRange(selectedRange) > end {
            let start = min(selectedRange.location, end)
            selectedRange = NSRange(location: start, length: end - start)
        }
        let line = paragraph(at: selectedRange.location)
        let inside = withoutBreak(line)
        let place = selectedRange.location
        let before = place > inside.location ? textStorage.attributes(at: place - 1, effectiveRange: nil) : nil
        let after = place < NSMaxRange(inside) ? textStorage.attributes(at: place, effectiveRange: nil) : nil
        let (left, right) = (before.map { style(in: $0) }, after.map { style(in: $0) })
        // Bold and italic go on. The rest has no button to turn it off, so it only goes on from inside.
        let goesOn = (left ?? right ?? []).intersection([.bold, .italic])
        let link = before.flatMap { self.link(in: $0) }
        typing = (kind(of: line), goesOn.union((left ?? []).intersection(right ?? [])), link == after.flatMap { self.link(in: $0) } ? link : nil)
        follow()
    }

    private func follow() {
        typingAttributes = look.attributes(typing.kind, typing.style, typing.link)
        onSelection(active)
    }

    private var active: Set<NoteTool> {
        var tools: Set<NoteTool> = []
        let kinds = paragraphs(in: selectedRange).map { kind(of: $0) }
        if kinds.allSatisfy({ $0.titleLevel != nil }) { tools.insert(.title) }
        if kinds.allSatisfy({ $0 == .bullet }) { tools.insert(.list) }
        if kinds.allSatisfy({ $0 == .number }) { tools.insert(.numbers) }
        let style = selectedStyle
        if style.contains(.bold) { tools.insert(.bold) }
        if style.contains(.italic) { tools.insert(.italic) }
        if link != nil { tools.insert(.link) }
        return tools
    }

    /// What all the selected words have.
    private var selectedStyle: NoteStyle {
        guard selectedRange.length > 0 else { return typing.style }
        var shared: NoteStyle?
        for part in paragraphs(in: selectedRange).map({ NSIntersectionRange(withoutBreak($0), selectedRange) }) where part.length > 0 {
            textStorage.enumerateAttributes(in: part) { found, _, _ in
                shared = shared?.intersection(style(in: found)) ?? style(in: found)
            }
        }
        return shared ?? []
    }

    // MARK: - The bar

    func use(_ tool: NoteTool) {
        let isOn = active.contains(tool)
        switch tool {
        case .bold: turn(.bold, on: !isOn)
        case .italic: turn(.italic, on: !isOn)
        // The same title as the web's button.
        case .title: make(isOn ? .body : .title2)
        case .list: make(isOn ? .body : .bullet)
        case .numbers: make(isOn ? .body : .number)
        case .link: break // it asks for the address first
        }
    }

    private func turn(_ style: NoteStyle, on isOn: Bool) {
        guard selectedRange.length > 0 else {
            if isOn { typing.style.insert(style) } else { typing.style.remove(style) }
            return follow()
        }
        set(style, on: isOn, in: selectedRange)
        settle()
    }

    private func set(_ style: NoteStyle, on isOn: Bool, in range: NSRange) {
        var parts: [(NSRange, NoteStyle)] = []
        textStorage.enumerateAttributes(in: range) { found, part, _ in
            parts.append((part, isOn ? self.style(in: found).union(style) : self.style(in: found).subtracting(style)))
        }
        for (part, style) in parts { textStorage.addAttribute(.noteStyle, value: style.rawValue, range: part) }
        paint(range)
    }

    private func make(_ kind: NoteKind) {
        let selection = selectedRange
        change {
            // Only a paragraph can hold a break: each part becomes a line of its own.
            let lines = words.paragraphRange(for: selection)
            if kind != .body { textStorage.mutableString.replaceOccurrences(of: NoteLine.softBreak, with: "\n", range: lines) }
            paint(lines, as: kind)
            selectedRange = selection
        }
        settle()
    }

    /// The link under the cursor, or the one all the selected words share.
    var link: (url: URL, range: NSRange)? {
        let place = min(selectedRange.location, end)
        var range = NSRange()
        guard textStorage.length > 0,
              let url = textStorage.attribute(.noteLink, at: place, longestEffectiveRange: &range, in: all) as? URL,
              place > range.location || selectedRange.length > 0,
              NSMaxRange(selectedRange) <= NSMaxRange(range)
        else { return nil }
        return (url, range)
    }

    /// Links the selected words, or changes or takes away the link under the cursor. With nothing
    /// selected it writes the name of the site.
    func setLink(_ url: URL?) {
        var range = link?.range ?? selectedRange
        change {
            if range.length == 0 {
                guard let url else { return }
                let host = url.host() ?? url.absoluteString
                let name = host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
                textStorage.replaceCharacters(in: range, with: NSAttributedString(string: name, attributes: look.attributes(typing.kind, typing.style)))
                range.length = name.utf16.count
            }
            textStorage.removeAttribute(.noteLink, range: range)
            if let url {
                for part in paragraphs(in: range).map({ NSIntersectionRange(withoutBreak($0), range) }) where part.length > 0 {
                    textStorage.addAttribute(.noteLink, value: url, range: part)
                }
            }
            paint(range)
            selectedRange = NSRange(location: NSMaxRange(range), length: 0)
        }
        settle()
    }

    // MARK: - The keyboard

    func textView(_ textView: UITextView, shouldChangeTextIn range: NSRange, replacementText text: String) -> Bool {
        let line = paragraph(at: range.location)
        let kind = kind(of: line)
        announced = nil

        if text == "\n" {
            // Return on an empty line leaves the list.
            if line.length == 1, kind != .body { make(.body) } else { breakLine(at: range) }
            return false
        }
        if text.count > 1, kind != .code, let pasted = NoteFormat.pasted(text) {
            insert(pasted, in: range)
            return false
        }
        announced = text
        return true
    }

    func textViewDidChange(_ textView: UITextView) {
        // Half-written characters, as in Japanese, are the keyboard's until they're done.
        guard markedTextRange == nil else { return }
        let typed = announced
        announced = nil
        mend()
        settle(isTyping: true)
        if let typed, typed.count == 1 { obeyMarkdown(typed) }
    }

    /// Not left to iOS: in a list it writes a space of its own on the new line.
    private func breakLine(at range: NSRange) {
        let kind = kind(of: paragraph(at: range.location))
        change {
            textStorage.replaceCharacters(in: range, with: NSAttributedString(string: "\n", attributes: look.attributes(kind, [])))
            mend()
            let above = paragraph(at: range.location), below = paragraph(at: range.location + 1)
            if kind.titleLevel != nil {
                // A title is one line: what goes before or after it is ordinary text.
                if above.length == 1 { paint(above, as: .body) } else if below.length == 1 { paint(below, as: .body) }
            }
            selectedRange = NSRange(location: range.location + 1, length: 0)
        }
        settle()
        scrollRangeToVisible(selectedRange)
    }

    func textViewDidChangeSelection(_ textView: UITextView) {
        guard markedTextRange == nil, textStorage.length > 0 else { return }
        refresh()
        // Once the field has its new height, if a line was added.
        DispatchQueue.main.async { [weak self] in self?.showCursor() }
    }

    /// iOS keeps the line being written over the keyboard, but the bar on top of it could cover it.
    @objc private func showCursor() {
        guard isFirstResponder, selectedRange.length == 0, let place = selectedTextRange?.end,
              let bar = inputAccessoryView, let barWindow = bar.window, let screen = window?.screen.coordinateSpace
        else { return }
        let page = sequence(first: self as UIView, next: \.superview).dropFirst().lazy.compactMap { $0 as? UIScrollView }.first
        let line = convert(caretRect(for: place), to: screen).maxY + 8
        let hidden = line - barWindow.convert(bar.convert(bar.bounds, to: barWindow), to: screen).minY
        guard let page, hidden > 0, hidden.isFinite else { return }
        page.setContentOffset(CGPoint(x: page.contentOffset.x, y: page.contentOffset.y + hidden), animated: !UIAccessibility.isReduceMotionEnabled)
    }

    /// Deleting at the start of a list line, a title or a quote takes that away before joining lines.
    override func deleteBackward() {
        guard markedTextRange == nil else { return super.deleteBackward() }
        var range = selectedRange
        if range.length == 0 {
            let line = paragraph(at: range.location)
            if range.location == line.location, kind(of: line) != .body { return make(.body) }
            if range.location == 0 { return }
            range = words.rangeOfComposedCharacterSequence(at: range.location - 1)
        }
        // In a list, iOS leaves a space of its own on the line it empties. The rest is iOS's.
        let touched = [paragraph(at: range.location), paragraph(at: NSMaxRange(range))].map { kind(of: $0) }
        guard touched.contains(.bullet) || touched.contains(.number) else { return super.deleteBackward() }
        change {
            textStorage.deleteCharacters(in: range)
            mend()
            selectedRange = NSRange(location: range.location, length: 0)
        }
        settle(isTyping: true)
        scrollRangeToVisible(selectedRange)
    }

    private func insert(_ lines: [NoteLine], in range: NSRange) {
        let line = paragraph(at: range.location)
        let isEmpty = NSMaxRange(range) >= NSMaxRange(withoutBreak(line)) && range.location == line.location
        let kind = kind(of: line)
        let text = NSMutableAttributedString()
        for (index, line) in lines.enumerated() {
            let goesOn = index == 0 && (!isEmpty || line.kind == .body)
            text.append(look.text(goesOn ? NoteLine(kind, line.runs) : line))
        }
        text.deleteCharacters(in: NSRange(location: text.length - 1, length: 1))
        change {
            textStorage.replaceCharacters(in: range, with: text)
            mend()
            selectedRange = NSRange(location: range.location + text.length, length: 0)
        }
        settle()
    }

    // MARK: - For those who know Markdown

    private static let lineMarks: [(Regex<Substring>, NoteKind)] = [
        (#/[-*+] /#, .bullet), (#/1\. /#, .number), (#/> /#, .quote),
        (#/# /#, .title1), (#/## /#, .title2), (#/### /#, .title3), (#/#### /#, .title4), (#/##### /#, .title5), (#/###### /#, .title6),
    ]

    private static let wordMarks: [(Regex<(Substring, Substring)>, NoteStyle)] = [
        (#/\*\*([^*\s](?:[^*]*[^*\s])?)\*\*$/#, .bold), (#/__([^_\s](?:[^_]*[^_\s])?)__$/#, .bold),
        (#/~~([^~\s](?:[^~]*[^~\s])?)~~$/#, .strike), (#/`([^`]+)`$/#, .code),
        (#/(?:^|[^*\w])\*([^*\s](?:[^*]*[^*\s])?)\*$/#, .italic), (#/(?:^|[^_\w])_([^_\s](?:[^_]*[^_\s])?)_$/#, .italic),
    ]

    /// «- » starts a list and «**this**» is bold, as they're written.
    private func obeyMarkdown(_ typed: String) {
        let place = selectedRange.location
        let line = paragraph(at: place)
        let kind = kind(of: line)
        guard selectedRange.length == 0, place > line.location, kind != .code else { return }
        let before = words.substring(with: NSRange(location: line.location, length: place - line.location))

        if typed == " ", kind == .body, let (_, made) = Self.lineMarks.first(where: { before.wholeMatch(of: $0.0) != nil }) {
            change {
                textStorage.deleteCharacters(in: NSRange(location: line.location, length: before.utf16.count))
                paint(paragraph(at: line.location), as: made)
                selectedRange = NSRange(location: line.location, length: 0)
            }
            return settle()
        }
        guard "*_~`".contains(typed) else { return }
        for (mark, style) in Self.wordMarks {
            guard let found = before.firstMatch(of: mark) else { continue }
            let inner = NSRange(found.output.1.startIndex..<found.output.1.endIndex, in: before)
            let width = style == .bold || style == .strike ? 2 : 1
            let range = NSRange(location: line.location + inner.location - width, length: inner.length)
            change {
                textStorage.deleteCharacters(in: NSRange(location: line.location + NSMaxRange(inner), length: width))
                textStorage.deleteCharacters(in: NSRange(location: range.location, length: width))
                set(style, on: true, in: range)
                selectedRange = NSRange(location: NSMaxRange(range), length: 0)
            }
            settle()
            typing.style.remove(style)
            return follow()
        }
    }
}
