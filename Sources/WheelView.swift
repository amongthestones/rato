import UIKit

/// The scroll wheel: a ribbed cylinder seen from above.
final class WheelView: UIView {
    static let notch = 13.0

    /// How far the wheel has rolled, in points.
    var roll = 0.0 { didSet { setNeedsDisplay() } }

    override init(frame: CGRect) {
        super.init(frame: frame)
        isOpaque = false
        contentMode = .redraw
        isUserInteractionEnabled = false
    }

    required init?(coder: NSCoder) { fatalError() }

    override func draw(_ rect: CGRect) {
        let body = UIBezierPath(roundedRect: bounds, cornerRadius: bounds.width / 2)
        Palette.wheel.setFill()
        body.fill()
        body.addClip()
        let radius = bounds.height / 2, step = Self.notch / radius
        var angle = (roll / radius).truncatingRemainder(dividingBy: step) - .pi / 2
        while angle < .pi / 2 {
            // Ribs bunch up and thin out where the wheel curves away
            let facing = cos(angle)
            if facing > 0.15 {
                Palette.rib.withAlphaComponent(facing).setFill()
                UIRectFill(CGRect(x: 0, y: bounds.midY + radius * sin(angle) - facing, width: bounds.width, height: 2 * facing))
            }
            angle += step
        }
    }
}
