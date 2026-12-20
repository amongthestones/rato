import Foundation

private let pointsPerMM = 6.1

/// Keeps one finger's position steady: heavy smoothing when slow, almost none when fast (One Euro filter).
/// Expects one sample per frame. Positions are in points.
struct SteadyPoint {
    private(set) var output: CGPoint
    var isHeld: Bool { lock != nil }

    private var smooth: CGPoint
    private var lastRaw: CGPoint
    private var velocity = CGPoint.zero
    private var offset = CGPoint.zero
    private var lock: (origin: CGPoint, radius: Double)?

    private static let minCutoff = 3.0
    private static let cutoffPerSpeed = 0.5

    init(_ point: CGPoint) {
        output = point
        smooth = point
        lastRaw = point
        // A landing finger flattens and shifts a little, which shouldn't move the pointer
        lock = (point, 0.8 * pointsPerMM)
    }

    /// Keeps the pointer still until the finger really moves, so a click lands where it was aimed.
    mutating func hold() { lock = (smooth, pointsPerMM) }

    /// Ends a hold without a jump.
    mutating func letGo() {
        guard lock != nil else { return }
        offset = CGPoint(x: output.x - smooth.x, y: output.y - smooth.y)
        lock = nil
    }

    mutating func update(_ raw: CGPoint, dt: Double) {
        guard dt > 0 else { return }
        func blend(_ cutoff: Double) -> Double { 1 / (1 + 1 / (2 * .pi * cutoff * dt)) }
        func mix(_ a: CGPoint, _ b: CGPoint, _ k: Double) -> CGPoint {
            CGPoint(x: a.x + (b.x - a.x) * k, y: a.y + (b.y - a.y) * k)
        }
        velocity = mix(velocity, CGPoint(x: (raw.x - lastRaw.x) / dt, y: (raw.y - lastRaw.y) / dt), blend(4))
        lastRaw = raw
        let speed = hypot(velocity.x, velocity.y) / pointsPerMM
        smooth = mix(smooth, raw, blend(Self.minCutoff + Self.cutoffPerSpeed * speed))

        if let lock {
            guard hypot(smooth.x - lock.origin.x, smooth.y - lock.origin.y) > lock.radius else { return }
            letGo()
        }
        output = CGPoint(x: smooth.x + offset.x, y: smooth.y + offset.y)
    }
}

/// Scan times must never go backwards, or the iPad miscalculates speed.
struct ReportClock {
    private var last = 0.0
    mutating func stamp(_ time: TimeInterval) -> TimeInterval {
        last = max(time, last + 0.001)
        return last
    }
}
