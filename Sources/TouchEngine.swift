import Foundation

/// Turns fingers into trackpad reports. Rato makes the clicks itself, so they work whatever the
/// iPad's Tap to Click setting is. Movement and gestures go through for iPadOS to interpret.
final class TouchEngine<ID: Hashable> {
    enum Button: UInt8 { case primary = 1, secondary = 2 }

    var size = CGSize(width: 400, height: 800)
    var holdToDrag = true

    var onReport: (TouchFrame) -> Void = { _ in }
    var onButton: (_ isDown: Bool) -> Void = { _ in }

    private enum Contact: Hashable { case finger(ID), click, wheelLeft, wheelRight }

    private var tracker = ContactTracker<Contact>()
    private var fingers: [ID: SteadyPoint] = [:]
    private var clock = ReportClock()
    private var landed = 0.0
    private var mostFingers = 0
    private var isReporting = false
    private var heldButtons: [ID: Button] = [:]
    private var isHoldDragging = false
    /// The finger pressing a button, which can also slide to drag.
    private var press: (id: ID, point: SteadyPoint)?
    private var wheel: (id: ID, start: CGPoint, point: SteadyPoint)?
    private var clickEnds: TimeInterval?

    /// Long enough for a tap, short enough that a resting finger reaches the iPad and stops a scroll.
    private static var tapLimit: Double { 0.2 }
    private static var clickLength: Double { 0.05 }
    private static var holdDelay: Double { 0.4 }

    var needsTicks: Bool { !fingers.isEmpty || clickEnds != nil || !heldButtons.isEmpty || wheel != nil }

    // MARK: Input

    func down(_ id: ID, at point: CGPoint, time: TimeInterval) {
        finishClick(time)
        if fingers.isEmpty {
            landed = time
            mostFingers = 0
            // The click button had its own contact; the real finger takes over
            if tracker.contains(.click) { lift([.click], time) }
        }
        fingers[id] = SteadyPoint(point)
        mostFingers = max(mostFingers, fingers.count)
        guard wheel == nil else { return }
        if isReporting {
            add(id)
            report(time)
        } else if fingers.count >= 3 || tracker.buttons != 0 {
            startReporting(time)
        }
    }

    func up(_ ids: [ID], cancelled: Bool, time: TimeInterval) {
        let lifted = ids.filter { fingers[$0] != nil }
        guard !lifted.isEmpty else { return }
        let last = lifted.compactMap { fingers[$0]?.output }.first ?? .zero
        lifted.forEach { fingers[$0] = nil }

        if isReporting {
            if fingers.isEmpty, isHoldDragging {
                isHoldDragging = false
                setButton(.primary, down: false)
            }
            lift(lifted.map(Contact.finger), time, cancelled: cancelled)
        }
        guard fingers.isEmpty, wheel == nil else { return }
        let isTap = !isReporting && !cancelled && time - landed < Self.tapLimit + 0.05
        isReporting = false
        if isTap { click(mostFingers == 2 ? .secondary : .primary, at: last, time) }
    }

    /// One of the two mouse buttons.
    func buttonDown(_ id: ID, _ button: Button, at point: CGPoint, time: TimeInterval) {
        finishClick(time)
        // A finger resting on the wheel must not get in the way of a click
        if let wheel { wheelUp(wheel.id, cancelled: true, time: time) }
        heldButtons[id] = button
        setButton(button, down: true)
        if fingers.isEmpty {
            if !tracker.contains(.click) {
                tracker.down(.click, at: point, in: size)
                press = (id, SteadyPoint(point))
            }
            report(time)
        } else if isReporting {
            report(time)
        } else {
            startReporting(time)
        }
    }

    func buttonUp(_ id: ID, time: TimeInterval) {
        guard let button = heldButtons.removeValue(forKey: id) else { return }
        if press?.id == id { press = nil }
        if !heldButtons.values.contains(button) { setButton(button, down: false) }
        if heldButtons.isEmpty, tracker.contains(.click) { lift([.click], time) } else { report(time) }
    }

    /// The iPad gets two fingers moving together, so it scrolls and coasts as it does on a trackpad.
    /// Returns false while something is being dragged.
    func wheelDown(_ id: ID, at point: CGPoint, time: TimeInterval) -> Bool {
        finishClick(time)
        guard wheel == nil, tracker.buttons == 0 else { return false }
        if isReporting { lift(fingers.keys.map(Contact.finger), time, cancelled: true) }
        isReporting = false
        wheel = (id, point, SteadyPoint(point))
        // At once, because resting a finger on the wheel stops a scroll that is still coasting
        tracker.down(.wheelLeft, at: wheelContact(-1), in: size)
        tracker.down(.wheelRight, at: wheelContact(1), in: size)
        report(time)
        return true
    }

    func wheelUp(_ id: ID, cancelled: Bool, time: TimeInterval) {
        guard let wheel, wheel.id == id else { return }
        self.wheel = nil
        // Without movement the iPad would take it for a two-finger tap, which is a right click
        lift([.wheelLeft, .wheelRight], time, cancelled: cancelled || wheel.point.isHeld)
        guard !fingers.isEmpty else { return }
        // A finger that rested on the palm meanwhile must not turn into a hold to drag
        fingers.keys.forEach { fingers[$0]?.letGo() }
        startReporting(time)
    }

    private func wheelContact(_ side: Double) -> CGPoint {
        let rolled = wheel.map { $0.point.output.y - $0.start.y } ?? 0
        return CGPoint(x: size.width / 2 + side * 50, y: size.height / 2 + rolled)
    }

    /// Once per frame, with the latest finger positions.
    func tick(_ positions: [ID: CGPoint], time: TimeInterval, dt: Double) {
        if let clickEnds, time >= clickEnds { finishClick(time) }
        for (id, point) in positions { fingers[id]?.update(point, dt: dt) }
        if let id = wheel?.id {
            if let point = positions[id] { wheel?.point.update(point, dt: dt) }
            tracker.move(.wheelLeft, to: wheelContact(-1), in: size)
            tracker.move(.wheelRight, to: wheelContact(1), in: size)
            report(time)
            return
        }
        if fingers.isEmpty, let id = press?.id, let point = positions[id], tracker.contains(.click) {
            press?.point.update(point, dt: dt)
            if let press { tracker.move(.click, to: press.point.output, in: size) }
            report(time)
        }
        guard !fingers.isEmpty else { return }

        if !isReporting {
            guard time - landed >= Self.tapLimit || fingers.values.contains(where: { !$0.isHeld }) else { return }
            startReporting(time)
            return
        }
        if holdToDrag, !isHoldDragging, tracker.buttons == 0, mostFingers == 1,
           time - landed >= Self.holdDelay, let id = fingers.keys.first, fingers[id]?.isHeld == true {
            fingers[id]?.hold()
            isHoldDragging = true
            setButton(.primary, down: true)
        }
        // Holding one of several fingers still would look like a pinch or a turn
        if fingers.count > 1 { fingers.keys.forEach { fingers[$0]?.letGo() } }
        for (id, finger) in fingers { tracker.move(.finger(id), to: finger.output, in: size) }
        report(time)
    }

    // MARK: Reports

    private func startReporting(_ time: TimeInterval) {
        isReporting = true
        if fingers.count > 1 { fingers.keys.forEach { fingers[$0]?.letGo() } }
        fingers.keys.forEach(add)
        report(time)
    }

    private func add(_ id: ID) {
        guard let finger = fingers[id] else { return }
        tracker.down(.finger(id), at: finger.output, in: size)
    }

    private func report(_ time: TimeInterval) { onReport(tracker.snapshot(at: clock.stamp(time))) }

    private func lift(_ contacts: [Contact], _ time: TimeInterval, cancelled: Bool = false) {
        if let frame = tracker.up(contacts, cancelled: cancelled, at: clock.stamp(time)) { onReport(frame) }
    }

    // MARK: Clicks

    private func click(_ button: Button, at point: CGPoint, _ time: TimeInterval) {
        tracker.down(.click, at: point, in: size)
        setButton(button, down: true)
        report(time)
        clickEnds = time + Self.clickLength
    }

    private func finishClick(_ time: TimeInterval) {
        guard clickEnds != nil else { return }
        clickEnds = nil
        tracker.buttons = 0
        lift([.click], time)
    }

    private func setButton(_ button: Button, down: Bool) {
        let before = tracker.buttons
        if down { tracker.buttons |= button.rawValue } else { tracker.buttons &= ~button.rawValue }
        if before != tracker.buttons { onButton(down) }
    }
}
