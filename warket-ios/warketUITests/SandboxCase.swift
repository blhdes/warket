//
//  SandboxCase.swift
//
//  What every check of the robot shares. The checks answer the boxes of the
//  app's test list, by their names (scripts/device-test/checklist.py prints them).
//  scripts/device-test/device-test.sh runs them on the iPhone, never the
//  simulator, and turns the results into one report.
//
//  The robot only opens the test app: the real one's code with invented data,
//  which can't reach the iPhone's own. It never opens the real app, and only
//  changes a setting of the iPhone with its owner's yes (`changesSettings`).
//

import XCTest

@MainActor
class SandboxCase: XCTestCase {
    static let bundleIdentifier = "com.blhdes.warket.pruebas"

    lazy var app = XCUIApplication(bundleIdentifier: SandboxCase.bundleIdentifier)
    private(set) var words = Words(language: Pretend.language)

    /// The robot can't go on: something it needs isn't there.
    struct Lost: Error, CustomStringConvertible { let description: String }

    // MARK: - Opening the test app

    /// How the app should look. Only the app: the iPhone's own settings stay as they are.
    struct Look {
        /// For the names of the pictures.
        let name: String
        var language = Pretend.language
        /// Nil leaves it as the iPhone has it.
        var isDark: Bool?
        /// `XXXL` is the largest without the accessibility ones, `AccessibilityXXXL` the largest of all.
        var textSize: String?
        /// iOS's bold text.
        var isBold = false

        static let usual = Look(name: "usual")
        static let light = Look(name: "light", isDark: false)
        static let dark = Look(name: "dark", isDark: true)
        static let largeText = Look(name: "large-text", textSize: "XXXL")
        static let largestText = Look(name: "largest-text", textSize: "AccessibilityXXXL")
        static func inLanguage(_ language: String) -> Look { Look(name: language, language: language) }

        /// As iOS calls it.
        fileprivate var category: String? { textSize.map { "UICTContentSizeCategory" + $0 } }
    }

    /// Opens the test app with everything as the check wants to find it (see
    /// `SandboxStart.swift`). With `startOver` nil it opens as the last time left it.
    ///
    /// `orders` are the app's own `SANDBOX_…` ones, without the prefix, and
    /// `settings` go over what the app has saved in `UserDefaults`.
    func open(
        startOver recipe: String? = "normal", look: Look = .usual, away: String? = nil, isSlow: Bool = false,
        orders: [String: String] = [:], settings: [String: String] = [:]
    ) throws {
        step = "opening the test app"
        words = Words(language: look.language)
        var environment = ["SANDBOX_TEST": name]
        environment["SANDBOX_START_OVER"] = recipe
        environment["SANDBOX_LOOK"] = look.isDark.map { $0 ? "dark" : "light" }
        environment["SANDBOX_BOLD"] = look.isBold ? "1" : nil
        environment["SANDBOX_AWAY"] = away
        environment["SANDBOX_SLOW"] = isSlow ? "1" : nil
        for (order, value) in orders { environment["SANDBOX_\(order)"] = value }
        app.launchEnvironment = environment

        var arguments = ["-AppleLanguages", "(\(look.language))", "-AppleLocale", words.locale.identifier]
        if let category = look.category { arguments += ["-UIPreferredContentSizeCategoryName", category] }
        for (key, value) in settings { arguments += ["-\(key)", value] }
        app.launchArguments = arguments
        app.launch()

        guard app.wait(for: .runningForeground, timeout: 30) else { throw lost("The test app didn't open") }
        try need(stateLine, "the test app's line for the robot", within: 15)

        // Pictures of the wrong look would be worse than none.
        let looks = try now(until: { state in
            (look.isDark == nil || state.looks.isDark == look.isDark) && (look.category == nil || state.looks.textSize == look.category)
        }).looks
        if let isDark = look.isDark, looks.isDark != isDark { throw lost("The app didn't turn \(look.name)") }
        if let category = look.category, looks.textSize != category { throw lost("The app didn't take that size of text: it has \(looks.textSize)") }
    }

    /// Everything the robot does goes to whatever is in front, so it stops if
    /// that isn't the test app (a call, a message someone opened…).
    func stayInFront() throws {
        guard app.state == .runningForeground else { throw lost("The test app isn't in front any more") }
    }

    // MARK: - What the test app says

    /// The line the test app keeps up to date for the robot (`SandboxScreen`).
    struct State: Decodable {
        let world: World
        let senses: Senses
        let looks: Looks
    }

    struct Looks: Decodable {
        let isDark: Bool, textSize: String
        let isBold: Bool, hasContrast: Bool, isOpaque: Bool, isStill: Bool
    }

    struct Senses: Decodable {
        /// The latest messages the app has said with VoiceOver, and how many in all.
        let said: [String], saidCount: Int
        /// The same with its vibrations.
        let felt: [String], feltCount: Int

        /// The messages since `earlier`.
        func said(since earlier: Senses) -> [String] { Array(said.suffix(max(saidCount - earlier.saidCount, 0))) }
        func felt(since earlier: Senses) -> [String] { Array(felt.suffix(max(feltCount - earlier.feltCount, 0))) }
    }

    private var stateLine: XCUIElement { app.descendants(matching: .any)["sandbox.state"] }

    /// The invented data, and what the app has said and vibrated, right now.
    func now() throws -> State {
        guard stateLine.exists else { throw lost("The line for the robot isn't on screen") }
        do {
            return try JSONDecoder().decode(State.self, from: Data(stateLine.label.utf8))
        } catch {
            throw lost("The line for the robot can't be read: \(error)")
        }
    }

    /// The same, once `isReady`, or as it is when the time is up.
    @discardableResult
    func now(within seconds: TimeInterval = 6, until isReady: (State) -> Bool) throws -> State {
        let deadline = Date().addingTimeInterval(seconds)
        var state = try now()
        while !isReady(state), Date() < deadline {
            rest(0.2)
            state = try now()
        }
        return state
    }

    // MARK: - Waiting

    /// Where the robot is, for the report if it stops.
    var step = "starting"

    func lost(_ why: String) -> Lost {
        snap("lost", why)
        return Lost(description: why)
    }

    /// Waits for something the check can't go on without.
    @discardableResult
    func need(_ element: XCUIElement, _ what: String, within seconds: TimeInterval = 8) throws -> XCUIElement {
        step = "waiting for \(what)"
        guard element.waitForExistence(timeout: seconds) else { throw lost("\(what) never showed") }
        return element
    }

    /// Seconds until `isReady`, or nil if it isn't in time.
    func time(upTo limit: TimeInterval = 10, until isReady: () throws -> Bool) rethrows -> TimeInterval? {
        let start = Date()
        repeat {
            if try isReady() { return Date().timeIntervalSince(start) }
            rest(0.05)
        } while Date().timeIntervalSince(start) < limit
        return nil
    }

    func rest(_ seconds: TimeInterval) { RunLoop.current.run(until: Date(timeIntervalSinceNow: seconds)) }

    // MARK: - Writing it down

    enum Status: String, Codable { case pass, fail, review, skip, lost }

    private struct Result: Codable {
        let id: String, title: String, status: Status, note: String
    }

    /// Halfway through a gesture there's no way to take a picture, so the
    /// report cuts some out of the screen recording at this time. Or the whole
    /// piece, for what has to be seen moving.
    private struct Moment: Codable {
        let id: String, name: String, from: Date, to: Date, isClip: Bool
    }

    private var promised: [String] = []
    private var results: [Result] = []
    private var moments: [Moment] = []
    private var trouble: String?

    /// The boxes this check answers. If the robot stops before one of them,
    /// the report says so instead of leaving it out.
    func covers(_ ids: String...) { promised += ids }

    func note(_ id: String, _ title: String, _ status: Status, _ note: String = "") {
        results.append(Result(id: id, title: title, status: status, note: note))
    }

    func check(_ id: String, _ title: String, _ passed: Bool, _ note: String = "") {
        self.note(id, title, passed ? .pass : .fail, note)
        if !passed { snap(id, "failed") }
    }

    /// For times: XCTest's own waits are in them, so a slow one is for a look, not a failure.
    func check(_ id: String, _ title: String, seconds: TimeInterval?, under limit: TimeInterval) {
        guard let seconds else { return check(id, title, false, "It never happened") }
        note(id, title, seconds < limit ? .pass : .review,
             String(format: "%.1f s (expected under %.1f; the robot's own waits count too)", seconds, limit))
    }

    /// A picture of the whole screen, for the report.
    func snap(_ id: String, _ name: String) {
        let picture = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        picture.name = "\(id)__\(name)"
        picture.lifetime = .keepAlways
        add(picture)
    }

    /// Right after a gesture that ended with the finger still for `seconds`.
    func moment(_ id: String, _ name: String, heldFor seconds: TimeInterval) {
        let end = Date()
        moments.append(Moment(id: id, name: name, from: end.addingTimeInterval(-seconds), to: end, isClip: false))
    }

    func clip(_ id: String, _ name: String, since start: Date) {
        moments.append(Moment(id: id, name: name, from: start, to: Date(), isClip: true))
    }

    /// Apple's own accessibility check. What it finds goes to the report for a look.
    func audit(_ id: String, _ title: String, _ types: XCUIAccessibilityAuditType) {
        var findings: [String] = []
        do {
            try app.performAccessibilityAudit(for: types) { issue in
                let element = issue.element?.label ?? issue.element?.identifier ?? "?"
                findings.append("\(issue.compactDescription) (\(element.prefix(40)))")
                return true
            }
            note(id, title, findings.isEmpty ? .pass : .review, findings.isEmpty ? "No findings" : findings.joined(separator: "; "))
        } catch {
            note(id, title, .review, "The audit couldn't run: \(error.localizedDescription)")
        }
    }

    // MARK: - The iPhone's own settings

    /// First thing in a check that needs one of them changed. They're the person's: without their
    /// yes for this run (`device-test.sh --settings`, which also puts them back) it doesn't go on.
    func changesSettings() throws {
        guard ProcessInfo.processInfo.environment["MAY_CHANGE_SETTINGS"] == "yes" else {
            throw Lost(description: "It changes the iPhone's settings, and nobody has said yes to that")
        }
    }

    // MARK: - Before and after each check

    override func setUp() async throws {
        continueAfterFailure = false
    }

    override func tearDown() async throws {
        for id in promised where !results.contains(where: { $0.id == id }) {
            note(id, "The robot didn't get here", .lost, "It stopped at: \(step)\(trouble.map { ". \($0)" } ?? "")")
        }
        attach(results, as: "checks")
        if !moments.isEmpty { attach(moments, as: "moments") }
        app.terminate()
    }

    nonisolated override func record(_ issue: XCTIssue) {
        let words = issue.compactDescription
        if Thread.isMainThread { MainActor.assumeIsolated { trouble = words } }
        super.record(issue)
    }

    private func attach(_ things: some Encodable, as kind: String) {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .secondsSince1970
        do {
            let file = XCTAttachment(data: try encoder.encode(things), uniformTypeIdentifier: "public.json")
            file.name = "\(kind)__\(name)"
            file.lifetime = .keepAlways
            add(file)
        } catch {
            XCTFail("Couldn't write the \(kind) of \(name) down: \(error)")
        }
    }
}
