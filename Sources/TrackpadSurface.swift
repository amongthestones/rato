import SwiftUI
import UIKit

struct TrackpadSurface: UIViewRepresentable {
    let link: TrackpadLink
    let holdToDrag: Bool
    let showsButtons: Bool
    @Binding var activity: String

    func makeUIView(context: Context) -> TouchView {
        let view = TouchView(link: link)
        view.engine.onActivity = { activity = $0.label }
        return view
    }

    func updateUIView(_ view: TouchView, context: Context) {
        view.engine.holdToDrag = holdToDrag
        view.showsButtons = showsButtons
    }
}

final class TouchView: UIView {
    let engine = TouchEngine<ObjectIdentifier>()
    var showsButtons = true { didSet { setNeedsLayout() } }

    private var fingers: [ObjectIdentifier: (touch: UITouch, mark: CALayer)] = [:]
    private var pressedButtons: [ObjectIdentifier: UIView] = [:]
    private var ticker: CADisplayLink?
    private var lastTick = 0.0
    private let leftButton = UIView()
    private let rightButton = UIView()
    private let seam = UIView()
    private let divider = UIView()
    private let clickDown = UIImpactFeedbackGenerator(style: .rigid)
    private let clickUp = UIImpactFeedbackGenerator(style: .light)

    init(link: TrackpadLink) {
        super.init(frame: .zero)
        isMultipleTouchEnabled = true
        backgroundColor = Palette.surface
        isAccessibilityElement = true
        accessibilityLabel = String(localized: "Trackpad")
        accessibilityTraits = .allowsDirectInteraction
        for button in [leftButton, rightButton] {
            button.isUserInteractionEnabled = false
            button.backgroundColor = Palette.surface
            addSubview(button)
        }
        for line in [seam, divider] {
            line.isUserInteractionEnabled = false
            line.backgroundColor = Palette.line
            addSubview(line)
        }
        engine.onReport = { link.send($0) }
        engine.onButton = { [weak self] isDown in
            (isDown ? self?.clickDown : self?.clickUp)?.impactOccurred()
        }
    }

    required init?(coder: NSCoder) { fatalError() }

    override func layoutSubviews() {
        super.layoutSubviews()
        engine.size = bounds.size
        let height: CGFloat = showsButtons ? 84 : 0, half = bounds.width / 2
        leftButton.frame = CGRect(x: 0, y: bounds.height - height, width: half, height: height)
        rightButton.frame = CGRect(x: half, y: bounds.height - height, width: half, height: height)
        let top = bounds.height - height
        seam.frame = CGRect(x: 0, y: top, width: bounds.width, height: 1)
        divider.frame = CGRect(x: half - 0.5, y: top, width: 1, height: height)
        seam.isHidden = !showsButtons
        divider.isHidden = !showsButtons
        #if DEBUG
        // For App Store images: the Simulator can't hold two fingers down
        if ProcessInfo.processInfo.arguments.contains("-demoFingers"), layer.sublayers?.count == 4 {
            _ = addMark(at: CGPoint(x: bounds.width * 0.4, y: bounds.height * 0.46))
            _ = addMark(at: CGPoint(x: bounds.width * 0.62, y: bounds.height * 0.42))
        }
        #endif
    }

    // MARK: Touches

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
        let now = CACurrentMediaTime()
        for touch in touches {
            let id = ObjectIdentifier(touch), point = touch.preciseLocation(in: self)
            if showsButtons, point.y >= leftButton.frame.minY {
                let isLeft = point.x < bounds.midX
                let button = isLeft ? leftButton : rightButton
                button.backgroundColor = Palette.pressed
                pressedButtons[id] = button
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
        for id in touches.map(ObjectIdentifier.init) {
            if let button = pressedButtons.removeValue(forKey: id) {
                if !pressedButtons.values.contains(button) { button.backgroundColor = Palette.surface }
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
        let now = CACurrentMediaTime()
        let points = fingers.mapValues { $0.touch.preciseLocation(in: self) }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        for (id, point) in points { fingers[id]?.mark.position = point }
        CATransaction.commit()
        engine.tick(points, time: now, dt: now - lastTick)
        lastTick = now
        if !engine.needsTicks {
            ticker?.invalidate()
            ticker = nil
        }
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
