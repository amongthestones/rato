import Foundation

struct Contact: Equatable {
    var x: UInt16
    var y: UInt16
    var touching = true
    /// False tells the iPad to discard the touch instead of treating it as a tap.
    var confident = true
}

/// One trackpad input report.
struct TouchFrame: Equatable {
    var scanTime: UInt16 = 0
    var buttons: UInt8 = 0
    var contacts = [Contact?](repeating: nil, count: HIDDescriptor.fingerCount)

    static let empty = TouchFrame()

    var data: Data {
        var out = Data([UInt8(scanTime & 0xFF), UInt8(scanTime >> 8), buttons])
        for (index, contact) in contacts.enumerated() {
            guard let c = contact else { out.append(contentsOf: [0, 0, 0, 0]); continue }
            out.append((c.touching ? 1 : 0) | (c.confident ? 2 : 0) | UInt8(index) << 2)
            out.append(UInt8(c.x & 0xFF))
            out.append(UInt8(c.x >> 8) | UInt8(c.y & 0x0F) << 4)
            out.append(UInt8(c.y >> 4))
        }
        return out
    }

    /// True when the two frames differ only in position or time, so the older one can be dropped.
    func isSameGesture(as other: TouchFrame) -> Bool {
        buttons == other.buttons && zip(contacts, other.contacts).allSatisfy {
            $0?.touching == $1?.touching && $0?.confident == $1?.confident
        }
    }
}

/// Gives each finger a stable slot and turns touch events into frames.
struct ContactTracker<ID: Hashable> {
    private var slots: [ID: Int] = [:]
    private var frame = TouchFrame()

    var buttons: UInt8 {
        get { frame.buttons }
        set { frame.buttons = newValue }
    }

    func contains(_ id: ID) -> Bool { slots[id] != nil }

    mutating func down(_ id: ID, at point: CGPoint, in size: CGSize) {
        guard slots[id] == nil,
              let slot = frame.contacts.firstIndex(where: { $0 == nil }) else { return }
        slots[id] = slot
        frame.contacts[slot] = Self.contact(point, size)
    }

    mutating func move(_ id: ID, to point: CGPoint, in size: CGSize) {
        guard let slot = slots[id] else { return }
        frame.contacts[slot] = Self.contact(point, size)
    }

    func snapshot(at time: TimeInterval) -> TouchFrame {
        var copy = frame
        copy.scanTime = Self.scanTime(time)
        return copy
    }

    /// The lifted finger is reported once more at its last position, as the guidelines require.
    mutating func up(_ ids: [ID], cancelled: Bool, at time: TimeInterval) -> TouchFrame? {
        let lifted = ids.compactMap { slots.removeValue(forKey: $0) }
        guard !lifted.isEmpty else { return nil }
        for slot in lifted {
            frame.contacts[slot]?.touching = false
            frame.contacts[slot]?.confident = !cancelled
        }
        let report = snapshot(at: time)
        for slot in lifted { frame.contacts[slot] = nil }
        return report
    }

    static func scanTime(_ time: TimeInterval) -> UInt16 {
        UInt16((time * 10_000).truncatingRemainder(dividingBy: 65_536))
    }

    /// iOS doesn't report screen density; this is within a few percent on every iPhone.
    static var mmPerPoint: Double { 0.164 }
    static var surfacePoints: Double { HIDDescriptor.surfaceMM / mmPerPoint }

    static func contact(_ p: CGPoint, _ size: CGSize) -> Contact {
        let surface = HIDDescriptor.surfaceMM
        let fit = min(1, surface / max(size.width * mmPerPoint, size.height * mmPerPoint, 1))
        func unit(_ v: CGFloat, _ length: CGFloat) -> UInt16 {
            let mm = (v - length / 2) * mmPerPoint * fit + surface / 2
            let raw = (mm / surface * Double(HIDDescriptor.logicalMax)).rounded()
            return UInt16(min(max(raw, 0), Double(HIDDescriptor.logicalMax)))
        }
        // iPadOS counts up from the bottom edge (checked on a real iPad; Apple's guide doesn't say)
        return Contact(x: unit(p.x, size.width), y: unit(size.height - p.y, size.height))
    }
}
