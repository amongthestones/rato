import Foundation

enum Activity {
    case idle, moving, scrolling, gesture, click, secondaryClick, dragging

    var label: String {
        switch self {
        case .idle: ""
        case .moving: String(localized: "Moving")
        case .scrolling: String(localized: "Scrolling")
        case .gesture: String(localized: "Gesture")
        case .click: String(localized: "Click")
        case .secondaryClick: String(localized: "Right click")
        case .dragging: String(localized: "Dragging")
        }
    }
}

/// Turns fingers into trackpad reports. Rato makes the clicks itself, so they work whatever the
/// iPad's Tap to Click setting is. Movement and gestures go through for iPadOS to interpret.
final class TouchEngine<ID: Hashable> {
    enum Button: UInt8 { case primary = 1, secondary = 2 }

    var size = CGSize(width: 400, height: 800)
    var holdToDrag = true

    var onReport: (TouchFrame) -> Void = { _ in }
    var onButton: (_ isDown: Bool) -> Void = { _ in }
    var onActivity: (Activity) -> Void = { _ in }

    private enum Contact: Hashable { case finger(ID), click }

    private var tracker = ContactTracker<Contact>()
    private var fingers: [ID: SteadyPoint] = [:]
    private var clock = ReportClock()
    private var landed = 0.0
    private var mostFingers = 0
    private var isReporting = false
    private var heldButtons: [ID: Button] = [:]
    private var isHoldDragging = false
    private var clickEnds: TimeInterval?
    private var activity = Activity.idle { didSet { if activity != oldValue { onActivity(activity) } } }

    /// Long enough for a tap, short enough that a resting finger reaches the iPad and stops a scroll.
    private static var tapLimit: Double { 0.2 }
    private static var clickLength: Double { 0.05 }
    private static var holdDelay: Double { 0.4 }

    var needsTicks: Bool { !fingers.isEmpty || clickEnds != nil || !heldButtons.isEmpty }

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
        guard fingers.isEmpty else { return }
        let isTap = !isReporting && !cancelled && time - landed < Self.tapLimit + 0.05
        isReporting = false
        if isTap { click(mostFingers == 2 ? .secondary : .primary, at: last, time) }
        else if heldButtons.isEmpty { activity = .idle }
    }

    /// One of the two buttons along the bottom edge.
    func buttonDown(_ id: ID, _ button: Button, at point: CGPoint, time: TimeInterval) {
        finishClick(time)
        heldButtons[id] = button
        setButton(button, down: true)
        if fingers.isEmpty {
            if !tracker.contains(.click) { tracker.down(.click, at: point, in: size) }
            report(time)
        } else if isReporting {
            report(time)
        } else {
            startReporting(time)
        }
        activity = button == .primary ? .click : .secondaryClick
    }

    func buttonUp(_ id: ID, time: TimeInterval) {
        guard let button = heldButtons.removeValue(forKey: id) else { return }
        if !heldButtons.values.contains(button) { setButton(button, down: false) }
        if heldButtons.isEmpty, tracker.contains(.click) { lift([.click], time) } else { report(time) }
        if fingers.isEmpty { activity = .idle }
    }

    /// Once per frame, with the latest finger positions.
    func tick(_ positions: [ID: CGPoint], time: TimeInterval, dt: Double) {
        if let clickEnds, time >= clickEnds { finishClick(time) }
        guard !fingers.isEmpty else { return }
        for (id, point) in positions { fingers[id]?.update(point, dt: dt) }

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
        updateActivity()
    }

    // MARK: Reports

    private func startReporting(_ time: TimeInterval) {
        isReporting = true
        if fingers.count > 1 { fingers.keys.forEach { fingers[$0]?.letGo() } }
        fingers.keys.forEach(add)
        report(time)
        updateActivity()
    }

    private func add(_ id: ID) {
        guard let finger = fingers[id] else { return }
        tracker.down(.finger(id), at: finger.output, in: size)
    }

    private func report(_ time: TimeInterval) { onReport(tracker.snapshot(at: clock.stamp(time))) }

    private func lift(_ contacts: [Contact], _ time: TimeInterval, cancelled: Bool = false) {
        if let frame = tracker.up(contacts, cancelled: cancelled, at: clock.stamp(time)) { onReport(frame) }
    }

    private func updateActivity() {
        if tracker.buttons != 0 {
            if fingers.values.contains(where: { !$0.isHeld }) { activity = .dragging }
            else { activity = tracker.buttons == Button.secondary.rawValue ? .secondaryClick : .click }
        } else {
            activity = fingers.count == 1 ? .moving : fingers.count == 2 ? .scrolling : .gesture
        }
    }

    // MARK: Clicks

    private func click(_ button: Button, at point: CGPoint, _ time: TimeInterval) {
        tracker.down(.click, at: point, in: size)
        setButton(button, down: true)
        report(time)
        clickEnds = time + Self.clickLength
        activity = button == .primary ? .click : .secondaryClick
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
