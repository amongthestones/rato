import SwiftUI
import UIKit

struct MouseSurface: UIViewRepresentable {
    let link: TrackpadLink
    let isLive: Bool
    let holdToDrag: Bool

    func makeUIView(context: Context) -> MouseView { MouseView(link: link) }

    func updateUIView(_ view: MouseView, context: Context) {
        view.engine.holdToDrag = holdToDrag
        view.isLive = isLive
    }
}

final class MouseView: UIView {
    let engine = TouchEngine<ObjectIdentifier>()
    var isLive = true {
        didSet {
            isUserInteractionEnabled = isLive
            isAccessibilityElement = isLive
            wheel.alpha = isLive ? 1 : 0.35
        }
    }

    private var shape: MouseShape { MouseShape(frame: bounds.insetBy(dx: 0.5, dy: 0.5)) }
    private var fingers: [ObjectIdentifier: (touch: UITouch, mark: CALayer)] = [:]
    private var pressed: [ObjectIdentifier: (touch: UITouch, isLeft: Bool)] = [:]
    private var rolling: (touch: UITouch, y: Double)?
    private var spin = 0.0
    private let wheel = WheelView()
    private var ticker: CADisplayLink?
    private var lastTick = 0.0
    private let clickDown = UIImpactFeedbackGenerator(style: .rigid)
    private let clickUp = UIImpactFeedbackGenerator(style: .light)
    private let notch = UISelectionFeedbackGenerator()

    init(link: TrackpadLink) {
        super.init(frame: .zero)
        isMultipleTouchEnabled = true
        isOpaque = false
        contentMode = .redraw
        isAccessibilityElement = true
        accessibilityLabel = String(localized: "Mouse")
        accessibilityTraits = .allowsDirectInteraction
        addSubview(wheel)
        engine.onReport = { link.send($0) }
        engine.onButton = { [weak self] isDown in
            (isDown ? self?.clickDown : self?.clickUp)?.impactOccurred()
        }
    }

    required init?(coder: NSCoder) { fatalError() }

    // MARK: Look

    override func layoutSubviews() {
        super.layoutSubviews()
        engine.size = bounds.size
        wheel.frame = shape.wheel
        #if DEBUG
        // For App Store images: the Simulator can't hold two fingers down
        let arguments = ProcessInfo.processInfo.arguments
        if arguments.contains("-demoFingers"), layer.sublayers?.count == 1 {
            _ = addMark(at: CGPoint(x: bounds.width * 0.4, y: bounds.height * 0.7))
            _ = addMark(at: CGPoint(x: bounds.width * 0.62, y: bounds.height * 0.67))
        }
        #endif
    }

    override func draw(_ rect: CGRect) {
        guard let context = UIGraphicsGetCurrentContext() else { return }
        let shape = shape
        context.saveGState()
        context.addPath(shape.outline)
        context.clip()
        Palette.surface.setFill()
        context.fill(bounds)
        var sides = Set(pressed.values.map(\.isLeft))
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-demoPress") { sides.insert(true) }
        #endif
        Palette.pressed.setFill()
        for isLeft in sides {
            context.addPath(shape.button(isLeft: isLeft))
            context.fillPath()
        }
        Palette.line.setStroke()
        context.setLineWidth(1.5)
        context.addPath(shape.seams)
        context.strokePath()
        // The slot the wheel sits in
        Palette.page.setFill()
        let slot = shape.wheel.insetBy(dx: -5, dy: -5)
        context.addPath(CGPath(roundedRect: slot, cornerWidth: slot.width / 2, cornerHeight: slot.width / 2, transform: nil))
        context.fillPath()
        context.restoreGState()
        Palette.line.setStroke()
        context.setLineWidth(1)
        context.addPath(shape.outline)
        context.strokePath()
    }

    override func point(inside point: CGPoint, with event: UIEvent?) -> Bool { shape.outline.contains(point) }

    // MARK: Touches

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        let now = CACurrentMediaTime(), shape = shape
        spin = 0
        for touch in touches {
            let id = ObjectIdentifier(touch), point = touch.preciseLocation(in: self)
            if shape.wheel.insetBy(dx: -12, dy: -12).contains(point) {
                guard rolling == nil, engine.wheelDown(id, at: point, time: now) else { continue }
                rolling = (touch, point.y)
                notch.prepare()
            } else if point.y < shape.seamY(at: point.x) {
                let isLeft = point.x < bounds.midX
                pressed[id] = (touch, isLeft)
                setNeedsDisplay()
                engine.buttonDown(id, isLeft ? .primary : .secondary, at: point, time: now)
            } else {
                fingers[id] = (touch, addMark(at: point))
                engine.down(id, at: point, time: now)
            }
        }
        clickDown.prepare()
        startTicking()
    }

    // No touchesMoved: `tick` reads positions, so movement always leaves at an even pace

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) {
        lift(touches, cancelled: false)
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) {
        lift(touches, cancelled: true)
    }

    private func lift(_ touches: Set<UITouch>, cancelled: Bool) {
        let now = CACurrentMediaTime()
        var lifted: [ObjectIdentifier] = []
        for touch in touches {
            let id = ObjectIdentifier(touch)
            if rolling?.touch === touch {
                rolling = nil
                if cancelled || UIAccessibility.isReduceMotionEnabled { spin = 0 }
                engine.wheelUp(id, cancelled: cancelled, time: now)
            } else if pressed.removeValue(forKey: id) != nil {
                setNeedsDisplay()
                engine.buttonUp(id, time: now)
            } else if let finger = fingers.removeValue(forKey: id) {
                finger.mark.removeFromSuperlayer()
                lifted.append(id)
            }
        }
        engine.up(lifted, cancelled: cancelled, time: now)
    }

    private func startTicking() {
        guard ticker == nil else { return }
        let display = CADisplayLink(target: self, selector: #selector(tick))
        // Matches the report rate promised to the iPad
        display.preferredFrameRateRange = CAFrameRateRange(minimum: 60, maximum: 60, preferred: 60)
        display.add(to: .main, forMode: .common)
        lastTick = CACurrentMediaTime()
        ticker = display
    }

    @objc private func tick() {
        let now = CACurrentMediaTime(), dt = now - lastTick
        lastTick = now
        var points = fingers.mapValues { $0.touch.preciseLocation(in: self) }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        for (id, point) in points { fingers[id]?.mark.position = point }
        CATransaction.commit()
        for (id, press) in pressed { points[id] = press.touch.preciseLocation(in: self) }
        if let rolling { points[ObjectIdentifier(rolling.touch)] = rolling.touch.preciseLocation(in: self) }
        engine.tick(points, time: now, dt: dt)
        turnWheel(dt)
        if !engine.needsTicks, rolling == nil, spin == 0 {
            ticker?.invalidate()
            ticker = nil
        }
    }

    /// Only what you see and feel. The iPad does the scrolling, and keeps going after a flick on its own.
    private func turnWheel(_ dt: Double) {
        var distance = 0.0
        if let rolling {
            let y = rolling.touch.preciseLocation(in: self).y
            distance = y - rolling.y
            self.rolling?.y = y
            if dt > 0 { spin = spin * 0.6 + distance / dt * 0.4 }
        } else if spin != 0 {
            distance = spin * dt
            spin *= pow(0.998, dt * 1000)
            if abs(spin) < 40 { spin = 0 }
        }
        guard distance != 0 else { return }
        let before = (wheel.roll / WheelView.notch).rounded(.down)
        wheel.roll += distance
        if (wheel.roll / WheelView.notch).rounded(.down) != before { notch.selectionChanged() }
    }

    private func addMark(at point: CGPoint) -> CALayer {
        let mark = CALayer()
        mark.bounds = CGRect(x: 0, y: 0, width: 64, height: 64)
        mark.cornerRadius = 32
        mark.backgroundColor = Palette.finger.resolvedColor(with: traitCollection).cgColor
        mark.position = point
        layer.addSublayer(mark)
        return mark
    }

    // Stops the iPhone's own three-finger undo and copy gestures
    override var editingInteractionConfiguration: UIEditingInteractionConfiguration { .none }
}
