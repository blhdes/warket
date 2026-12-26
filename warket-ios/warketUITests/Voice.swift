//
//  Voice.swift
//
//  VoiceOver, turned on for real: the robot goes from one thing to the next like
//  a person who can't see the screen, and writes down what iOS says out loud.
//

import XCTest

@available(iOS 27.0, *)
@MainActor
final class Voice {
    private let service = XCUIDevice.shared.voiceOverService
    private unowned let robot: SandboxCase
    /// Everything it has said, in order, with what the robot was doing.
    private(set) var story: [String] = []

    init(_ robot: SandboxCase) { self.robot = robot }

    func on() throws {
        robot.step = "turning VoiceOver on"
        try robot.changesSettings()
        // Whatever happens, it doesn't stay on.
        robot.addTeardownBlock { @MainActor [service] in if service.isEnabled { try service.disable() } }
        try service.enable()
        robot.rest(2)
    }

    func off() throws {
        robot.step = "turning VoiceOver off"
        try service.disable()
        robot.rest(1)
    }

    func tell(_ what: String) { story.append("── \(what)") }

    /// What it says about where it is, or nil if it stays quiet: at the end of the screen, for one.
    @discardableResult
    private func said(_ move: () throws -> XCUIVoiceOverService.Output) -> String? {
        do {
            let words = try move().utterance.trimmingCharacters(in: .whitespacesAndNewlines)
            story.append(words.isEmpty ? "(nothing)" : words)
            return words
        } catch {
            story.append("(quiet: \(error.localizedDescription))")
            return nil
        }
    }

    /// From here on, one by one, until it says the same twice or goes quiet.
    func listen(atMost limit: Int = 30) -> [String] {
        var heard = [said { try service.currentSpeech() }].compactMap(\.self)
        for _ in 0..<limit {
            guard let words = said({ try service.moveForward() }), words != heard.last else { break }
            heard.append(words)
        }
        return heard
    }

    /// Goes to what says these words, first back and then on. False if it's nowhere near.
    func go(to words: String, back: Int = 12, on: Int = 30) -> Bool {
        robot.step = "looking for «\(words)» by ear"
        if said({ try service.currentSpeech() })?.localizedCaseInsensitiveContains(words) == true { return true }
        for (count, move) in [(back, service.moveBackward), (on, service.moveForward)] {
            var last = "", repeats = 0
            for _ in 0..<count {
                guard let heard = said(move) else { break }
                if heard.localizedCaseInsensitiveContains(words) { return true }
                // At the end of the screen it says the last thing again.
                repeats = heard == last ? repeats + 1 : 0
                if repeats == 2 { break }
                last = heard
            }
        }
        return false
    }

    /// Two quick touches anywhere: VoiceOver presses what it's on, not what's under the finger.
    func press() {
        story.append("(two touches)")
        robot.spot(CGPoint(x: 0.5, y: 0.5)).doubleTap()
        robot.rest(1)
    }
}
