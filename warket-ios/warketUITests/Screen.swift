//
//  Screen.swift
//
//  How the robot finds things on screen, by the words a person would read.
//

import UIKit
import XCTest

/// One thing on screen, as it was when the robot looked.
struct Seen {
    let type: XCUIElement.ElementType
    let label: String, identifier: String, value: String
    let frame: CGRect
    let isSelected: Bool, isEnabled: Bool
}

extension SandboxCase {
    /// The line for the robot can have any word in it: never look in there.
    private static let stateIdentifier = "sandbox.state"

    // MARK: - Finding by words

    /// Something that says exactly `text`, or has it among other words (a
    /// button's icon can add its own name). Nil if it isn't there in time.
    func find(_ text: String, within seconds: TimeInterval = 8) -> XCUIElement? {
        let exactly = NSPredicate(format: "label == %@", text)
        let around = NSPredicate(format: "label CONTAINS %@ AND identifier != %@", text, Self.stateIdentifier)
        let anything = app.descendants(matching: .any)
        let queries = [app.buttons.matching(exactly), anything.matching(exactly), app.buttons.matching(around), anything.matching(around)]
        let deadline = Date().addingTimeInterval(seconds)
        repeat {
            for query in queries {
                if let found = front(query) { return found }
            }
            rest(0.1)
        } while Date() < deadline
        return nil
    }

    /// With several alike, the one that can be tapped: a sheet's own, not the one behind it.
    private func front(_ query: XCUIElementQuery) -> XCUIElement? {
        let all = query.allElementsBoundByIndex
        guard all.count > 1 else { return all.first }
        return all.first(where: \.isHittable) ?? all.last
    }

    func sees(_ text: String, within seconds: TimeInterval = 0) -> Bool { find(text, within: seconds) != nil }

    /// The title of a section or a card: iOS writes some in capitals.
    func sees(title: String, within seconds: TimeInterval = 2) -> Bool {
        app.staticTexts.matching(NSPredicate(format: "label ==[c] %@", title)).firstMatch.waitForExistence(timeout: seconds)
    }

    /// Waits for something to go away. False if it's still there when the time is up.
    func isGone(_ text: String, within seconds: TimeInterval = 5) -> Bool {
        time(upTo: seconds) { !sees(text) } != nil
    }

    /// Waits for a screen by its title.
    func needScreen(_ title: String, within seconds: TimeInterval = 8) throws {
        step = "waiting for the screen «\(title)»"
        guard time(upTo: seconds, until: { app.navigationBars[title].exists || app.staticTexts[title].exists }) != nil else {
            throw lost("The screen «\(title)» never showed")
        }
    }

    // MARK: - Touching

    func tap(_ text: String, within seconds: TimeInterval = 8) throws {
        step = "tapping «\(text)»"
        try stayInFront()
        guard let found = find(text, within: seconds) else { throw lost("There's no «\(text)» to tap") }
        found.tap()
    }

    func tap(_ element: XCUIElement, _ what: String, within seconds: TimeInterval = 8) throws {
        try need(element, what, within: seconds)
        step = "tapping \(what)"
        try stayInFront()
        element.tap()
    }

    /// Taps something that may be further down a list. What's off the screen
    /// doesn't exist for the robot until it scrolls there.
    func tapInList(_ text: String) throws {
        step = "looking for «\(text)» in the list"
        // Only rows that can be tapped: the screen behind the list can have the same words.
        let rows = app.buttons.matching(NSPredicate(format: "label == %@ OR label BEGINSWITH %@", text, text + ","))
        func row() -> XCUIElement? { rows.allElementsBoundByIndex.first(where: \.isHittable) ?? find(text, within: 0.4) }
        for _ in 0..<14 {
            // Not at the very bottom: a search field or a bar can float over the last rows.
            if let found = row(), found.isHittable, found.frame.midY < screenSize.height * 0.86 { return found.tap() }
            try drag(from: CGPoint(x: 0.5, y: 0.75), to: CGPoint(x: 0.5, y: 0.45), hold: 0.2)
        }
        // The end of the list, with nowhere further to scroll.
        if let found = row(), found.isHittable { return found.tap() }
        throw lost("«\(text)» isn't in the list")
    }

    /// Between the bar on top and the keyboard: what's under them can say it's there, and even that
    /// it can be tapped, but the touch would go to them.
    var openArea: (top: CGFloat, bottom: CGFloat) {
        let top = app.navigationBars.allElementsBoundByIndex.map(\.frame.maxY).max() ?? 0
        let keyboard = app.keyboards.firstMatch
        // The keyboard's own row of suggestions isn't in its frame.
        return (top, keyboard.exists ? min(keyboard.frame.minY - 50, screenSize.height) : screenSize.height)
    }

    /// Scrolls until it's there and can be tapped. Down, or back up if it has gone past it.
    @discardableResult
    func reveal(_ element: XCUIElement, _ what: String) throws -> XCUIElement {
        step = "scrolling to \(what)"
        for _ in 0..<14 {
            let (top, bottom) = openArea
            let isThere = element.exists
            if isThere, element.isHittable, (top...max(top, bottom)).contains(element.frame.midY) { return element }
            let isAbove = isThere && element.frame.midY < top
            let low = min(0.72, bottom / screenSize.height - 0.03), high = low - 0.3
            // Slow, because iOS adds the finger's push: a quick one goes past what it was looking for.
            try drag(from: CGPoint(x: 0.5, y: isAbove ? high : low), to: CGPoint(x: 0.5, y: isAbove ? low : high), speed: 300, hold: 0.3)
        }
        // At one end, with nowhere further to scroll, it can be nearer the edge.
        if element.exists, element.isHittable { return element }
        throw lost("\(what) isn't anywhere on this screen")
    }

    /// Waits until something has stopped moving: a touch on its way misses it.
    @discardableResult
    func settled(_ element: XCUIElement, _ what: String, within seconds: TimeInterval = 5) throws -> CGRect {
        var last = try need(element, what, within: seconds).frame
        _ = time(upTo: seconds) {
            rest(0.1)
            let frame = element.frame
            defer { last = frame }
            return frame == last
        }
        return last
    }

    /// Turns a switch on or off.
    func flip(_ title: String) throws {
        let row = try reveal(app.switches[title].firstMatch, "the switch «\(title)»")
        try stayInFront()
        let before = row.value as? String
        // Tapping the words of the row does nothing, only the switch itself.
        let handle = row.switches.firstMatch
        if handle.exists { handle.tap() }
        if row.value as? String == before {
            app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: row.frame.maxX - 28, dy: row.frame.midY)).tap()
        }
        guard time(upTo: 3, until: { row.value as? String != before }) != nil else { throw lost("The switch «\(title)» didn't move") }
    }

    /// Writes in a field, over what it says now.
    func type(_ text: String, in field: XCUIElement, _ what: String) throws {
        try tap(field, what)
        let old = (field.value as? String) ?? ""
        if !old.isEmpty, old != field.placeholderValue {
            app.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: old.count))
        }
        // To the app, not to the field: some are found by what they say, and that has just changed.
        app.typeText(text)
    }

    /// Answers one of the pretend questions of iOS, by the name its button has in
    /// the app's Sandbox folder.
    func answer(_ identifier: String, _ what: String) throws {
        let question = try need(app.alerts.firstMatch, "the question «\(what)»", within: 15)
        // iOS puts each button inside another with the same name.
        try tap(question.buttons[identifier].firstMatch, "the answer to «\(what)»")
    }

    // MARK: - Reading all of it

    /// Everything on screen, read in one go: asking for things one by one takes
    /// seconds. Leaves out what's under something modal for VoiceOver.
    func screen() throws -> [Seen] {
        var all: [Seen] = []
        func look(at element: any XCUIElementSnapshot) {
            if element.identifier != Self.stateIdentifier {
                all.append(Seen(
                    type: element.elementType, label: element.label, identifier: element.identifier,
                    value: element.value as? String ?? "", frame: element.frame,
                    isSelected: element.isSelected, isEnabled: element.isEnabled
                ))
            }
            element.children.forEach(look)
        }
        look(at: try app.snapshot())
        return all
    }

    /// Taps where something was. Quicker than `tap`, for what goes away by itself.
    func touch(_ seen: Seen) throws {
        try stayInFront()
        let corner = app.coordinate(withNormalizedOffset: .zero)
        corner.withOffset(CGVector(dx: seen.frame.midX, dy: seen.frame.midY)).tap()
    }

    var screenSize: CGSize { app.frame.size }

    // MARK: - What a person would notice

    /// Buttons that VoiceOver couldn't name.
    func nameless() throws -> [Seen] {
        try screen().filter { seen in
            seen.type == .button && seen.label.trimmingCharacters(in: .whitespaces).isEmpty && seen.frame.width > 0
        }
    }

    /// Texts that run over each other or off the sides, like «Título / Fecha». For a look, not a
    /// failure: two texts can share a place on purpose.
    func crowded() throws -> [String] {
        let size = screenSize
        let texts = try screen().filter { $0.type == .staticText && !$0.label.isEmpty && $0.frame.height > 0 && $0.frame.minY < size.height && $0.frame.maxY > 0 }
        var found = texts.filter { $0.frame.minX < -1 || $0.frame.maxX > size.width + 1 }.map { "«\($0.label.prefix(30))» goes off the side" }
        for (place, one) in texts.enumerated() {
            for other in texts.dropFirst(place + 1) where one.label != other.label {
                let shared = one.frame.intersection(other.frame)
                guard !shared.isNull else { continue }
                let smallest = min(one.frame.width * one.frame.height, other.frame.width * other.frame.height)
                if shared.width * shared.height > smallest / 4 { found.append("«\(one.label.prefix(30))» / «\(other.label.prefix(30))»") }
            }
        }
        return found
    }

    /// Each of these, from top to bottom, is in its own place: none over the one
    /// above, and none off the screen. For long languages and large texts.
    func apart(_ id: String, _ title: String, _ pieces: [(name: String, element: XCUIElement)]) {
        let missing = pieces.filter { !$0.element.exists }.map(\.name)
        let found = pieces.filter { $0.element.exists }.map { (name: $0.name, frame: $0.element.frame) }
        let over = zip(found, found.dropFirst()).filter { $0.frame.maxY > $1.frame.minY + 1 }.map { "\($1.name) over \($0.name)" }
        let bounds = CGRect(origin: .zero, size: screenSize).insetBy(dx: -1, dy: -1)
        let outside = found.filter { !bounds.contains($0.frame) }.map { "\($0.name) off the screen" }
        let wrong = over + outside + missing.map { "\($0) isn't there" }
        check(id, title, wrong.isEmpty, wrong.joined(separator: "; "))
    }

    /// One screen of the app in one look: its picture, and what can be measured.
    /// Someone still has to look at the picture: grey buttons and unreadable
    /// texts don't show up any other way.
    func look(_ id: String, at screen: String, _ look: Look) throws {
        step = "looking at \(screen)"
        try stayInFront()
        snap(id, "\(look.name)-\(screen)")
        let crowded = try crowded()
        if !crowded.isEmpty { note(id, "\(screen), \(look.name): texts on top of each other", .review, crowded.prefix(6).joined(separator: "; ")) }
        if look.textSize != nil { audit(id, "\(screen), \(look.name): texts that iOS sees cut off", [.textClipped]) }
    }

    // MARK: - Colours

    /// A picture of the whole screen, to look at its colours.
    func picture() -> Picture { Picture(XCUIScreen.main.screenshot().image) }

    struct Picture {
        private let whole: CGImage?
        private let scale: CGFloat

        init(_ image: UIImage) {
            whole = image.cgImage
            scale = image.scale
        }

        /// The colour of one point: red, green and blue, from 0 to 255. Empty if it's off the screen.
        func color(at point: CGPoint) -> [Int] {
            guard let dot = whole?.cropping(to: CGRect(x: Int(point.x * scale), y: Int(point.y * scale), width: 1, height: 1)) else { return [] }
            var bytes = [UInt8](repeating: 0, count: 4)
            let context = CGContext(
                data: &bytes, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            )
            context?.draw(dot, in: CGRect(x: 0, y: 0, width: 1, height: 1))
            return bytes.prefix(3).map(Int.init)
        }
    }

    /// How far apart two colours are: 0 is the same, and past 60 anyone sees it.
    func difference(_ one: [Int], _ other: [Int]) -> Int {
        guard one.count == 3, other.count == 3 else { return 0 }
        return Int(zip(one, other).map { Double(($0 - $1) * ($0 - $1)) }.reduce(0, +).squareRoot())
    }

    /// How many of these places have the same colour all over: a picture that never
    /// loaded is a plain square. Only useful if the invented ones never are.
    func plain(among places: [CGRect]) -> Int {
        let picture = picture()
        return places.count { place in
            let points = [(0.2, 0.25), (0.75, 0.25), (0.25, 0.75), (0.8, 0.7)].map { x, y in
                picture.color(at: CGPoint(x: place.minX + place.width * x, y: place.minY + place.height * y))
            }
            return points.allSatisfy { difference($0, points[0]) < 6 }
        }
    }
}
