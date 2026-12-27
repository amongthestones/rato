import CoreGraphics

/// The mouse seen from above. The app and `tools/icon.swift` both draw from this.
struct MouseShape {
    let frame: CGRect

    /// Phones are tall, so this only matters on wide screens.
    static let widest = 0.66

    var wheel: CGRect {
        let size = CGSize(width: frame.width * 0.135, height: frame.width * 0.34)
        return CGRect(x: frame.midX - size.width / 2, y: frame.minY + (seamEdge - frame.minY) * 0.56 - size.height / 2,
                      width: size.width, height: size.height)
    }

    /// Where the seam between the buttons and the palm meets the sides. It dips in the middle.
    private var seamEdge: Double { frame.minY + frame.height * 0.39 }
    private var seamDip: Double { frame.width * 0.07 }

    func seamY(at x: Double) -> Double {
        let t = min(max((x - frame.minX) / frame.width, 0), 1)
        return seamEdge + 2 * t * (1 - t) * seamDip
    }

    var outline: CGPath {
        let f = frame, k = 0.6
        let top = min(f.width * 0.44, f.height / 2), bottom = min(f.width * 0.5, f.height / 2), half = f.width / 2
        let path = CGMutablePath()
        path.move(to: CGPoint(x: f.midX, y: f.minY))
        path.addCurve(to: CGPoint(x: f.maxX, y: f.minY + top),
                      control1: CGPoint(x: f.midX + half * k, y: f.minY),
                      control2: CGPoint(x: f.maxX, y: f.minY + top * (1 - k)))
        path.addLine(to: CGPoint(x: f.maxX, y: f.maxY - bottom))
        path.addCurve(to: CGPoint(x: f.midX, y: f.maxY),
                      control1: CGPoint(x: f.maxX, y: f.maxY - bottom * (1 - k)),
                      control2: CGPoint(x: f.midX + half * k, y: f.maxY))
        path.addCurve(to: CGPoint(x: f.minX, y: f.maxY - bottom),
                      control1: CGPoint(x: f.midX - half * k, y: f.maxY),
                      control2: CGPoint(x: f.minX, y: f.maxY - bottom * (1 - k)))
        path.addLine(to: CGPoint(x: f.minX, y: f.minY + top))
        path.addCurve(to: CGPoint(x: f.midX, y: f.minY),
                      control1: CGPoint(x: f.minX, y: f.minY + top * (1 - k)),
                      control2: CGPoint(x: f.midX - half * k, y: f.minY))
        path.closeSubpath()
        return path
    }

    /// The seam under the buttons and the one between them.
    var seams: CGPath {
        let path = CGMutablePath()
        path.move(to: CGPoint(x: frame.minX, y: seamEdge))
        path.addQuadCurve(to: CGPoint(x: frame.maxX, y: seamEdge), control: CGPoint(x: frame.midX, y: seamEdge + seamDip))
        path.move(to: CGPoint(x: frame.midX, y: frame.minY))
        path.addLine(to: CGPoint(x: frame.midX, y: seamY(at: frame.midX)))
        return path
    }

    /// One button. Clip to `outline` before filling.
    func button(isLeft: Bool) -> CGPath {
        let side = isLeft ? frame.minX : frame.maxX, middle = CGPoint(x: frame.midX, y: seamY(at: frame.midX))
        let path = CGMutablePath()
        path.move(to: CGPoint(x: side, y: frame.minY))
        path.addLine(to: CGPoint(x: side, y: seamEdge))
        path.addQuadCurve(to: middle, control: CGPoint(x: (side + frame.midX) / 2, y: seamEdge + seamDip / 2))
        path.addLine(to: CGPoint(x: frame.midX, y: frame.minY))
        path.closeSubpath()
        return path
    }
}
