//
//  Gestures.swift
//
//  One finger. Places are parts of the screen's width and height: (0.5, 0.5)
//  is its centre.
//

import XCTest

extension SandboxCase {
    func spot(_ place: CGPoint) -> XCUICoordinate {
        app.coordinate(withNormalizedOffset: CGVector(dx: place.x, dy: place.y))
    }

    /// Touches, moves and lets go. The touch is short, so nothing takes it as a
    /// long press. With a `hold` the finger stops before letting go, so only the
    /// distance counts and not the push.
    func drag(from start: CGPoint, to end: CGPoint, speed: CGFloat = 900, hold: TimeInterval = 0.1) throws {
        try stayInFront()
        spot(start).press(forDuration: 0.05, thenDragTo: spot(end), withVelocity: XCUIGestureVelocity(speed), thenHoldForDuration: hold)
    }

    /// The same with the distance in points, for the line where a gesture starts to count.
    /// Slow: iOS adds the finger's push to the distance, and the robot's stop doesn't
    /// take it away. At 300 points a second, 40 counted as 83. At 80, as 51.
    func drag(from start: CGPoint, by points: CGVector, speed: CGFloat = 80, hold: TimeInterval = 0.5) throws {
        try stayInFront()
        let first = spot(start)
        first.press(forDuration: 0.05, thenDragTo: first.withOffset(points), withVelocity: XCUIGestureVelocity(speed), thenHoldForDuration: hold)
    }

    /// What's on screen halfway through a gesture. No picture can be taken then, so
    /// the finger stays still and the report cuts it out of the recording.
    func dragAndShow(_ id: String, _ name: String, from start: CGPoint, to end: CGPoint) throws {
        try drag(from: start, to: end, hold: 1.2)
        moment(id, name, heldFor: 1.2)
    }

    /// Closes a sheet that has no button for it, pulling it down from its top.
    func pullSheetDown() throws {
        step = "closing the sheet"
        try drag(from: CGPoint(x: 0.5, y: 0.1), to: CGPoint(x: 0.5, y: 0.95), speed: 1_500, hold: 0)
    }

    /// Goes to the Home Screen and comes back, as if someone looked at another app.
    func leaveAndComeBack(after seconds: TimeInterval = 1.5) throws {
        step = "leaving the app and coming back"
        try stayInFront()
        XCUIDevice.shared.press(.home)
        rest(seconds)
        app.activate()
        guard app.wait(for: .runningForeground, timeout: 10) else { throw lost("The test app didn't come back") }
    }
}
