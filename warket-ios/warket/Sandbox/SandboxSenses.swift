#if APP_SANDBOX
import Accessibility
import UIKit

// What the app says with VoiceOver and when it makes the iPhone vibrate. It all
// still happens; the test app also writes it down, because the robot can't hear
// or feel, and a message is only on screen for a moment.
//
// These have the same names as Apple's. Swift picks a type of the app over an
// imported one, so the app's code uses them without changing a line. SwiftUI's
// `.sensoryFeedback` doesn't go through here: its vibrations aren't written down.

/// The last messages and vibrations, for the line the robot reads.
@MainActor
enum SandboxSenses {
    struct Notes: Encodable {
        /// The latest ones, oldest first, and how many there have been in all.
        var said: [String] = [], saidCount = 0
        var felt: [String] = [], feltCount = 0
    }

    private(set) static var notes = Notes()

    static func said(_ message: String) {
        notes.said = (notes.said + [message]).suffix(12)
        notes.saidCount += 1
        SandboxScreen.write()
    }

    static func felt(_ vibration: String) {
        notes.felt = (notes.felt + [vibration]).suffix(24)
        notes.feltCount += 1
        SandboxScreen.write()
    }
}

// MARK: - VoiceOver

@MainActor
enum AccessibilityNotification {
    @MainActor
    struct Announcement {
        private let text: AttributedString
        init(_ text: AttributedString) { self.text = text }
        init(_ text: String) { self.text = AttributedString(text) }
        init(_ text: LocalizedStringResource) { self.text = AttributedString(localized: text) }

        func post() {
            Accessibility.AccessibilityNotification.Announcement(text).post()
            SandboxSenses.said(String(text.characters))
        }
    }

    // The others just go on.
    typealias LayoutChanged = Accessibility.AccessibilityNotification.LayoutChanged
    typealias ScreenChanged = Accessibility.AccessibilityNotification.ScreenChanged
    typealias PageScrolled = Accessibility.AccessibilityNotification.PageScrolled
}

// MARK: - Vibrations

// Not tied to the main thread, like Apple's: code that isn't either can use them in Swift 5.

nonisolated final class UIImpactFeedbackGenerator {
    typealias FeedbackStyle = UIKit.UIImpactFeedbackGenerator.FeedbackStyle
    private let style: FeedbackStyle
    init(style: FeedbackStyle) { self.style = style }

    func prepare() {}

    func impactOccurred(intensity: CGFloat = 1) {
        let style = style
        let name = switch style {
        case .light: "light"
        case .medium: "medium"
        case .heavy: "heavy"
        case .soft: "soft"
        case .rigid: "rigid"
        @unknown default: "other"
        }
        MainActor.assumeIsolated {
            UIKit.UIImpactFeedbackGenerator(style: style).impactOccurred(intensity: intensity)
            SandboxSenses.felt(name)
        }
    }
}

nonisolated final class UISelectionFeedbackGenerator {
    init() {}
    func prepare() {}

    func selectionChanged() {
        MainActor.assumeIsolated {
            UIKit.UISelectionFeedbackGenerator().selectionChanged()
            SandboxSenses.felt("tick")
        }
    }
}

nonisolated final class UINotificationFeedbackGenerator {
    typealias FeedbackType = UIKit.UINotificationFeedbackGenerator.FeedbackType
    init() {}
    func prepare() {}

    func notificationOccurred(_ type: FeedbackType) {
        MainActor.assumeIsolated {
            UIKit.UINotificationFeedbackGenerator().notificationOccurred(type)
            SandboxSenses.felt(type == .success ? "success" : type == .warning ? "warning" : "error")
        }
    }
}
#endif
