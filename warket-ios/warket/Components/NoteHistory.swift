import Foundation

/// Undo for the notes, by whole moments: letters and format come back together.
final class NoteHistory: UndoManager {
    struct Moment {
        var lines: [NoteLine]
        var selection: NSRange
    }

    var show: (Moment) -> Void = { _ in }
    private var past: [Moment] = []
    private var future: [Moment] = []
    private var now = Moment(lines: [], selection: NSRange())
    private var lastTyped = Date.distantPast

    override init() {
        super.init()
        disableUndoRegistration() // what iOS would write down here is never used
    }

    func start(from moment: Moment) {
        (past, future, now, lastTyped) = ([], [], moment, .distantPast)
    }

    /// False when nothing changed. What's typed without stopping is undone together.
    func add(_ moment: Moment, isTyping: Bool) -> Bool {
        defer { now = moment }
        if moment.lines == now.lines { return false }
        if !isTyping || Date.now.timeIntervalSince(lastTyped) > 1 { past = (past + [now]).suffix(100) }
        lastTyped = isTyping ? .now : .distantPast
        future = []
        return true
    }

    override var canUndo: Bool { !past.isEmpty }
    override var canRedo: Bool { !future.isEmpty }

    override func undo() {
        guard let moment = past.popLast() else { return }
        future.append(now)
        go(to: moment)
    }

    override func redo() {
        guard let moment = future.popLast() else { return }
        past.append(now)
        go(to: moment)
    }

    private func go(to moment: Moment) {
        (now, lastTyped) = (moment, .distantPast)
        show(moment)
    }
}
