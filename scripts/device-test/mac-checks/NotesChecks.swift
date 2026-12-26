import Foundation
import UIKit

/// The notes: from Markdown to what's on screen and back, and the field someone writes them in.
extension MacChecks {
    @MainActor
    static func notes() {
        func again(_ note: String) -> String { NoteFormat.markdown(from: NoteFormat.lines(from: note) ?? []) }
        let same = [
            "## Why\n\nServices **grow** and *cash* is ~~small~~ `big`.\n\n- One\n- Two\n\n1. A\n2. B\n\n> said\n> twice\n>\n> end\n\n```\nlet a = 1\n\nb\n```\n\n[t](https://x.com/a)",
            "a\nb", "5 * 3 * 2", "a_b_c", "AT&T", "- [ ] x\n- [x] y", "https://x.com/a_b?d=1*2 and more", "***a** b*", "**Title:** text", "<b>x</b>",
            #"\*literal\*"#, #"\- not a list"#, #"1\. not a list"#, "\\# no",
        ].filter { again($0) != $0 || !NoteFormat.canEdit($0) }
        check("Notes come back as they were", same.isEmpty, same.joined(separator: " ⏎ "))
        let ways = ["* a\n* b", "- a\n\n- b", "__a__ _b_", "a  \nb", "# T\ntext\n- a", "1. a\n1. b", ">a\n>b", ""].filter { !NoteFormat.canEdit($0) }
        check("… also with Markdown's other ways of saying the same", ways.isEmpty, ways.joined(separator: " ⏎ "))
        let held = ["| a | b |\n|---|---|\n| 1 | 2 |", "- a\n  - b", "---", "![x](https://x.com/i.png)", "```swift\na\n```", "3. c", "> a\n\n> b", "[t](https://x.com \"title\")"].filter { NoteFormat.canEdit($0) }
        check("What the editor can't hold stays as Markdown", held.isEmpty, held.joined(separator: " ⏎ "))
        let bold = again(NoteFormat.markdown(from: [NoteLine(.body, [NoteRun(text: "Yes. ", style: .bold), NoteRun(text: "no "), NoteRun(text: "(x)", style: .bold), NoteRun(text: "y")])]))
        check("Bold next to letters and spaces is still bold", NoteFormat.lines(from: bold)?.first?.runs.map(\.style) == [.bold, [], .bold, []], bold)

        var hand = Hand()
        hand.type("# Plan\nGrowth is "); hand.field.use(.bold); hand.type("fast"); hand.field.use(.bold); hand.type(" now\n- One\nTwo\n")
        check("An empty line of a list has its dot", hand.markers.last == "•", hand.markers.joined(separator: " | "))
        hand.type("\nAfter\n1. A\nB")
        check("Written with the bar and with marks", hand.saved == "# Plan\n\nGrowth is **fast** now\n\n- One\n- Two\n\nAfter\n\n1. A\n2. B", hand.saved)
        hand.field.selectedRange = (hand.field.text as NSString).range(of: "A\nB"); hand.field.selectedRange.length = 1
        hand.field.selectedRange = NSRange(location: hand.field.selectedRange.location + 1, length: 0); hand.type("\nnew")
        check("A line in the middle moves the numbers after it", hand.markers.suffix(3) == ["1. A", "2. new", "3. B"], hand.markers.joined(separator: " | "))
        let whole = hand.saved
        while hand.field.undoManager?.canUndo == true { hand.field.undoManager?.undo() }
        let start = hand.saved
        while hand.field.undoManager?.canRedo == true { hand.field.undoManager?.redo() }
        check("Undo goes to the start, and redo back", start.isEmpty && hand.saved == whole)

        hand = Hand("Some words here"); hand.select("words"); hand.field.use(.bold); hand.field.setLink(URL(string: "https://x.com/a")); hand.type("X")
        check("Bold and a link on what's selected", hand.saved == "Some **[words](https://x.com/a)X** here", hand.saved)
        hand.field.selectedRange = NSRange(location: 7, length: 0); hand.type("Z")
        check("Writing inside a link doesn't break it in two", hand.saved == "Some **[woZrds](https://x.com/a)X** here", hand.saved)
        var opens = false
        hand.field.textStorage.enumerateAttribute(.link, in: NSRange(location: 0, length: hand.field.textStorage.length)) { link, _, _ in opens = opens || link != nil }
        check("A link in the notes isn't one of iOS's, which opens when it's touched", !opens && hand.field.lines.contains { $0.runs.contains { $0.link != nil } })
        hand = Hand("a\nb\nc"); hand.field.selectAll(nil); hand.field.use(.numbers)
        check("Lines with breaks become a list", hand.saved == "1. a\n2. b\n3. c", hand.saved)
        hand.field.selectedRange = NSRange(location: 0, length: 0); hand.field.deleteBackward()
        check("Deleting at the start leaves the list", hand.saved == "a\n\n1. b\n2. c", hand.saved)
        hand = Hand("- a"); hand.toEnd(); hand.field.deleteBackward()
        check("Emptying a line of a list leaves nothing odd", hand.field.text == "\n" && hand.markers == ["•"])
        hand = Hand("intro"); hand.toEnd(); hand.type("\n"); hand.put("# Pasted\n\nLine **b**\n- one\n- two")
        check("Pasted Markdown has its format", hand.saved == "intro\n\n# Pasted\n\nLine **b**\n\n- one\n- two", hand.saved)
        hand = Hand("> quote\n\n```\ncode\n```\n\nSee ~~old~~"); hand.toEnd(); hand.type("!")
        check("What has no button is kept", hand.saved == "> quote\n\n```\ncode\n```\n\nSee ~~old~~!", hand.saved)
        hand = Hand(); hand.type("**big** and *it* `c` ~~s~~ 5*3*2")
        check("Marks work as they're written, and a sum isn't one", hand.saved == #"**big** and *it* `c` ~~s~~ 5\*3\*2"#, hand.saved)

        var bad = ""
        for round in 0..<120 where bad.isEmpty {
            let hand = Hand(["", "# T\n\nbody **b** x\n\n- a\n- b\n\n1. c\n2. d", "a\nb", "> q\n> r\n\n```\nc\n\nd\n```"][round % 4])
            for _ in 0..<50 where bad.isEmpty { bad = hand.doAnything() }
        }
        check("Whatever someone does, what's saved says what's on screen", bad.isEmpty, bad)
    }
}

/// Someone writing in the notes: the field is asked first and written in after, as the keyboard does.
@MainActor
private final class Hand {
    let field = NotesTextView(frame: CGRect(x: 0, y: 0, width: 340, height: 400), textContainer: nil)
    var saved = ""
    var forgets = true

    init(_ note: String = "") {
        field.smartInsertDeleteType = .no
        field.onChange = { [unowned self] in saved = NoteFormat.markdown(from: $0) }
        saved = note
        field.open(NoteFormat.lines(from: note) ?? [])
    }

    func type(_ text: String) { for letter in text { put(String(letter)) } }
    func put(_ text: String) {
        guard field.textView(field, shouldChangeTextIn: field.selectedRange, replacementText: text) else { return }
        // On the iPhone what's typed can arrive without the marks of the app (seen on 2026-12-26).
        if forgets { field.typingAttributes = field.typingAttributes.filter { !$0.key.rawValue.hasPrefix("warket.") } }
        field.insertText(text)
    }
    func select(_ words: String) { field.selectedRange = (field.text as NSString).range(of: words) }
    func toEnd() { field.selectedRange = NSRange(location: field.textStorage.length, length: 0) }

    /// The start of each line as it's drawn, with its dot or its number.
    var markers: [String] {
        var lines: [String] = []
        guard let layout = field.textLayoutManager else { return lines }
        layout.enumerateTextLayoutFragments(from: layout.documentRange.location, options: [.ensuresLayout]) { piece in
            let text = piece.textLineFragments.first?.attributedString.string ?? ""
            lines.append(text.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "\t", with: " "))
            return true
        }
        return lines
    }

    /// Something at random. Says what's wrong after it, or nothing.
    func doAnything() -> String {
        let length = field.textStorage.length
        forgets = Bool.random()
        switch Int.random(in: 0..<14) {
        case 0...3: type(["a", "b c", " ", "- ", "# ", "1. ", "*x*", "**", "é😀"].randomElement() ?? "")
        case 4, 5: type("\n")
        case 6, 7: for _ in 0...Int.random(in: 0...3) { field.deleteBackward() }
        case 8, 9: let place = Int.random(in: 0...length); field.selectedRange = NSRange(location: place, length: Int.random(in: 0...(length - place)))
        case 10: field.use(NoteTool.allCases.randomElement() ?? .bold)
        case 11: field.setLink([URL(string: "https://x.com"), nil].randomElement() ?? nil)
        case 12: field.undoManager?.undo()
        default: Bool.random() ? field.undoManager?.redo() : put("p **q**\n- r")
        }
        func words(_ lines: [NoteLine]) -> [String] { lines.flatMap { $0.text.components(separatedBy: .whitespacesAndNewlines) }.filter { !$0.isEmpty } }
        let isRight = words(field.lines) == words(NoteFormat.lines(from: saved) ?? []) && NoteFormat.canEdit(saved) && field.text.hasSuffix("\n")
        return isRight ? "" : "\(field.lines.map { "\($0.kind) \($0.text)" }) → \(saved.debugDescription)"
    }
}
