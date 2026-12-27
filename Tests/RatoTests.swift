import XCTest
@testable import Rato

final class RatoTests: XCTestCase {
    private func hex(_ data: Data) -> String { data.map { String(format: "%02X", $0) }.joined() }

    /// Reports from Apple's Accessory Design Guidelines, 14.3.3, without the report ID byte.
    func testFramesMatchApplesExamples() {
        var frame = TouchFrame()
        frame.contacts[0] = Contact(x: 0x114, y: 0x0F1)
        frame.contacts[1] = Contact(x: 0x114, y: 0x16C)
        frame.scanTime = 0x00A7
        XCTAssertEqual(hex(frame.data), "A700000314110F0714C116000000000000000000000000")

        frame = TouchFrame(scanTime: 0x0343, buttons: 1)
        frame.contacts[0] = Contact(x: 0x228, y: 0x12F)
        XCTAssertEqual(hex(frame.data), "4303010328F21200000000000000000000000000000000")

        frame = TouchFrame(scanTime: 0x03EA)
        frame.contacts[0] = Contact(x: 0x228, y: 0x12F, touching: false)
        XCTAssertEqual(hex(frame.data), "EA03000228F21200000000000000000000000000000000")
    }

    /// Reads the descriptor as a host does and adds up the bits in each report.
    func testDescriptorSizesMatchReports() {
        let bytes = [UInt8](HIDDescriptor.map)
        var i = 0, depth = 0, id = 0, size = 0, count = 0
        var bits: [String: Int] = [:]
        while i < bytes.count {
            let prefix = bytes[i]
            let length = [0, 1, 2, 4][Int(prefix & 3)]
            let value = (0..<length).reduce(0) { $0 | Int(bytes[i + 1 + $1]) << (8 * $1) }
            switch prefix & 0xFC {
            case 0x84: id = value
            case 0x74: size = value
            case 0x94: count = value
            case 0x80: bits["in\(id)", default: 0] += size * count
            case 0x90: bits["out\(id)", default: 0] += size * count
            case 0xB0: bits["feature\(id)", default: 0] += size * count
            case 0xA0: depth += 1
            case 0xC0: depth -= 1
            default: break
            }
            i += 1 + length
        }
        XCTAssertEqual(i, bytes.count)
        XCTAssertEqual(depth, 0)
        XCTAssertEqual(bits, ["in1": MediaKey.released.count * 8, "out1": 8,
                              "in3": TouchFrame.empty.data.count * 8, "feature3": 16])
        // Bluetooth caps a value at 512 bytes
        XCTAssertLessThanOrEqual(bytes.count, 512)
    }

    func testLiftIsReportedOnceThenCleared() throws {
        let size = CGSize(width: 400, height: 800)
        var tracker = ContactTracker<Int>()
        tracker.down(1, at: CGPoint(x: 200, y: 400), in: size)
        tracker.down(2, at: CGPoint(x: 300, y: 400), in: size)
        tracker.buttons = 1
        let first = try XCTUnwrap(tracker.up([1], cancelled: false, at: 1))
        XCTAssertEqual(first.contacts[0]?.touching, false)
        XCTAssertEqual(first.contacts[0]?.confident, true)
        XCTAssertEqual(first.buttons, 1)
        XCTAssertNil(tracker.snapshot(at: 1).contacts[0])
        XCTAssertEqual(tracker.snapshot(at: 1).contacts[1]?.touching, true)
        let last = try XCTUnwrap(tracker.up([2], cancelled: true, at: 1))
        XCTAssertEqual(last.contacts[1]?.confident, false)
    }

    func testSixthFingerIsIgnored() {
        var tracker = ContactTracker<Int>()
        for id in 1...6 { tracker.down(id, at: .zero, in: CGSize(width: 400, height: 800)) }
        XCTAssertTrue(tracker.contains(5))
        XCTAssertNil(tracker.up([6], cancelled: false, at: 0))
    }

    func testMovementKeepsItsScaleWhenThePhoneTurns() {
        typealias T = ContactTracker<Int>
        let tall = CGSize(width: 400, height: 800), wide = CGSize(width: 800, height: 400)
        func travel(_ s: CGSize) -> Int {
            Int(T.contact(CGPoint(x: 200, y: 100), s).x) - Int(T.contact(CGPoint(x: 100, y: 100), s).x)
        }
        XCTAssertEqual(travel(tall), travel(wide), accuracy: 1)
        XCTAssertEqual(T.contact(CGPoint(x: 200, y: 400), tall).x, 2048)
    }

    func testQueueDropsOnlyStaleMovement() {
        var queue = ReportQueue()
        var a = TouchFrame(); a.contacts[0] = Contact(x: 1, y: 1)
        var b = a; b.contacts[0]?.x = 2
        var lift = b; lift.contacts[0]?.touching = false
        [a, b, lift, a].forEach { queue.add(.touch($0)) }
        queue.add(.media(MediaKey.mute.report))
        queue.add(.media(MediaKey.released))
        XCTAssertEqual(queue.pending, [.touch(b), .touch(lift), .touch(a),
                                       .media(MediaKey.mute.report), .media(MediaKey.released)])
        var room = 2
        queue.drain { _ in room -= 1; return room >= 0 }
        XCTAssertEqual(queue.pending.count, 3)
    }

    func testMediaKey() {
        XCTAssertEqual(hex(MediaKey.volumeUp.report), "0000000000000001")
    }

    private let frame = 1.0 / 60

    func testRestingFingerDoesNotShake() {
        var steady = SteadyPoint(CGPoint(x: 100, y: 100))
        // Move first, so the landing lock is gone
        for i in 1...60 { steady.update(CGPoint(x: 100 + Double(i) * 3, y: 100), dt: frame) }
        for _ in 0..<60 { steady.update(CGPoint(x: 280, y: 100), dt: frame) }
        var low = steady.output.x, high = low
        for i in 0..<120 {
            steady.update(CGPoint(x: 280 + (i % 2 == 0 ? 0.5 : -0.5), y: 100), dt: frame)
            low = min(low, steady.output.x); high = max(high, steady.output.x)
        }
        XCTAssertLessThan(high - low, 0.35)
    }

    func testFastMovementKeepsUp() {
        var steady = SteadyPoint(.zero)
        for i in 1...30 { steady.update(CGPoint(x: Double(i) * 10, y: 0), dt: frame) }
        // Less than one frame behind, beyond the distance held at landing
        XCTAssertGreaterThan(steady.output.x, 300 - 10 - 10)
    }

    func testHeldPointerDoesNotJumpWhenItLetsGo() {
        var steady = SteadyPoint(.zero), last = CGPoint.zero
        for i in 1...60 {
            steady.update(CGPoint(x: Double(i), y: 0), dt: frame)
            XCTAssertLessThan(steady.output.x - last.x, 1.6)
            last = steady.output
        }
    }

    func testScanTimeNeverGoesBack() {
        var clock = ReportClock()
        XCTAssertEqual(clock.stamp(5), 5)
        XCTAssertGreaterThan(clock.stamp(4.99), 5)
    }

    // MARK: Engine

    private final class Run {
        let engine = TouchEngine<Int>()
        var frames: [TouchFrame] = []
        var now = 10.0
        init() { engine.onReport = { [unowned self] in frames.append($0) } }

        func down(_ id: Int, _ x: Double, _ y: Double) { engine.down(id, at: CGPoint(x: x, y: y), time: now) }
        func up(_ ids: Int...) { engine.up(ids, cancelled: false, time: now) }
        func tick(_ points: [Int: CGPoint] = [:], count: Int = 1) {
            for _ in 0..<count { now += 1.0 / 60; engine.tick(points, time: now, dt: 1.0 / 60) }
        }
        /// Moves the given fingers together.
        func drag(_ from: [Int: CGPoint], dx: Double = 0, dy: Double = 0, frames: Int = 60) {
            for i in 1...frames {
                let k = Double(i) / Double(frames)
                tick(from.mapValues { CGPoint(x: $0.x + dx * k, y: $0.y + dy * k) })
            }
        }
        var touching: [Int] { frames.map { $0.contacts.filter { $0?.touching == true }.count } }
    }

    func testTapIsOneClick() {
        let run = Run()
        run.down(1, 200, 400)
        run.tick([1: CGPoint(x: 202, y: 401)], count: 5)
        XCTAssertTrue(run.frames.isEmpty, "a tap stays hidden, so the iPad's own Tap to Click can't double it")
        run.up(1)
        run.tick(count: 10)
        XCTAssertEqual(run.frames.map(\.buttons), [1, 0])
        XCTAssertEqual(run.touching, [1, 0])
        XCTAssertFalse(run.engine.needsTicks)
    }

    func testTwoFingerTapIsASecondaryClick() {
        let run = Run()
        run.down(1, 150, 400); run.down(2, 250, 400)
        run.tick([1: CGPoint(x: 150, y: 400), 2: CGPoint(x: 250, y: 400)], count: 4)
        run.up(1); run.tick(count: 1); run.up(2); run.tick(count: 10)
        XCTAssertEqual(run.frames.map(\.buttons), [2, 0])
    }

    func testQuickDoubleTapIsTwoClicks() {
        let run = Run()
        run.down(1, 200, 400); run.tick(count: 2); run.up(1); run.tick(count: 1)
        run.down(2, 200, 400); run.tick(count: 2); run.up(2); run.tick(count: 10)
        XCTAssertEqual(run.frames.map(\.buttons), [1, 0, 1, 0])
    }

    func testMovingNeverClicks() {
        let run = Run()
        run.down(1, 100, 400)
        run.drag([1: CGPoint(x: 100, y: 400)], dx: 150, frames: 8)
        run.up(1); run.tick(count: 10)
        XCTAssertTrue(run.frames.allSatisfy { $0.buttons == 0 })
        XCTAssertGreaterThan(run.frames.count, 4)
    }

    func testHoldThenDrag() {
        let run = Run()
        let start = CGPoint(x: 100, y: 400)
        run.down(1, 100, 400)
        run.tick([1: start], count: 30)
        XCTAssertEqual(run.frames.last?.buttons, 1)
        run.drag([1: start], dx: 100)
        XCTAssertEqual(run.frames.last?.buttons, 1)
        run.up(1)
        XCTAssertEqual(run.frames.last?.buttons, 0)
    }

    func testClickButtonAloneAndWithAMovingFinger() {
        let run = Run()
        run.engine.buttonDown(9, .primary, at: CGPoint(x: 100, y: 780), time: run.now)
        XCTAssertEqual(run.frames.last?.buttons, 1)
        XCTAssertEqual(run.touching.last, 1)
        let start = CGPoint(x: 200, y: 300)
        run.down(1, 200, 300)
        run.drag([1: start], dx: 80)
        XCTAssertEqual(run.frames.last?.buttons, 1)
        XCTAssertEqual(run.touching.last, 1, "the thumb must not look like a second finger")
        run.engine.buttonUp(9, time: run.now)
        XCTAssertEqual(run.frames.last?.buttons, 0)
        XCTAssertEqual(run.touching.last, 1)
        run.up(1)
        XCTAssertEqual(run.touching.last, 0)
    }

    func testDraggingWithTheFingerThatPressesTheButton() {
        let run = Run()
        let start = CGPoint(x: 100, y: 200)
        run.engine.buttonDown(9, .primary, at: start, time: run.now)
        run.tick([9: CGPoint(x: 102, y: 201)], count: 10)
        XCTAssertEqual(Set(run.frames.map { $0.contacts[0]!.x }).count, 1, "a plain click must not move the pointer")
        run.drag([9: start], dx: 100)
        XCTAssertGreaterThan(run.frames.last!.contacts[0]!.x, run.frames[0].contacts[0]!.x + 300)
        XCTAssertTrue(run.frames.allSatisfy { $0.buttons == 1 })
        run.engine.buttonUp(9, time: run.now)
        XCTAssertEqual(run.frames.last?.buttons, 0)
        XCTAssertEqual(run.touching.last, 0)
        XCTAssertFalse(run.engine.needsTicks)
    }

    // MARK: Wheel

    func testWheelScrollsWithTwoFingers() {
        let run = Run()
        let start = CGPoint(x: 200, y: 160)
        XCTAssertTrue(run.engine.wheelDown(7, at: start, time: run.now))
        run.drag([7: start], dy: -80)
        XCTAssertTrue(run.touching.allSatisfy { $0 == 2 })
        let first = run.frames.first!.contacts, last = run.frames.last!.contacts
        XCTAssertGreaterThan(last[0]!.y, first[0]!.y + 200)
        XCTAssertEqual(last[0]!.y, last[1]!.y)
        XCTAssertEqual(last[0]!.x, first[0]!.x)
        run.engine.wheelUp(7, cancelled: false, time: run.now)
        XCTAssertEqual(run.frames.last?.contacts[0]?.confident, true)
        XCTAssertTrue(run.frames.allSatisfy { $0.buttons == 0 })
        XCTAssertFalse(run.engine.needsTicks)
    }

    func testTouchingTheWheelIsNotARightClick() {
        let run = Run()
        _ = run.engine.wheelDown(7, at: CGPoint(x: 200, y: 160), time: run.now)
        run.tick([7: CGPoint(x: 201, y: 161)], count: 4)
        run.engine.wheelUp(7, cancelled: false, time: run.now)
        XCTAssertEqual(run.frames.last?.contacts[0]?.confident, false)
        XCTAssertEqual(run.frames.last?.contacts[1]?.confident, false)
    }

    func testClickWorksWithAFingerRestingOnTheWheel() {
        let run = Run()
        _ = run.engine.wheelDown(7, at: CGPoint(x: 200, y: 160), time: run.now)
        run.tick(count: 3)
        run.engine.buttonDown(9, .primary, at: CGPoint(x: 100, y: 200), time: run.now)
        XCTAssertEqual(run.frames.last?.buttons, 1)
        XCTAssertEqual(run.touching.last, 1)
        run.engine.buttonUp(9, time: run.now)
        run.engine.wheelUp(7, cancelled: false, time: run.now)
        XCTAssertEqual(run.touching.last, 0)
        XCTAssertFalse(run.engine.needsTicks)
    }

    func testPointerFingerWaitsForTheWheel() {
        let run = Run()
        let palm = CGPoint(x: 200, y: 600), wheel = CGPoint(x: 200, y: 160)
        run.down(1, 200, 600)
        run.drag([1: palm], dx: 40)
        _ = run.engine.wheelDown(7, at: wheel, time: run.now)
        let before = run.frames.count
        run.drag([1: palm, 7: wheel], dy: 30)
        XCTAssertTrue(run.touching[before...].allSatisfy { $0 == 2 }, "three fingers would switch apps")
        run.engine.wheelUp(7, cancelled: false, time: run.now)
        run.tick([1: palm])
        XCTAssertEqual(run.touching.last, 1)
        run.up(1)
        XCTAssertEqual(run.touching.last, 0)
        XCTAssertTrue(run.frames.allSatisfy { $0.buttons == 0 })
    }

    func testAFingerRestingDuringAScrollDoesNotStartADrag() {
        let run = Run()
        let palm = CGPoint(x: 200, y: 600), wheel = CGPoint(x: 200, y: 160)
        run.down(1, 200, 600)
        _ = run.engine.wheelDown(7, at: wheel, time: run.now)
        run.tick([1: palm, 7: wheel], count: 40)
        run.engine.wheelUp(7, cancelled: false, time: run.now)
        run.tick([1: palm], count: 40)
        run.up(1)
        XCTAssertTrue(run.frames.allSatisfy { $0.buttons == 0 })
    }

    func testWheelIsIgnoredDuringADrag() {
        let run = Run()
        run.engine.buttonDown(9, .primary, at: CGPoint(x: 100, y: 200), time: run.now)
        XCTAssertFalse(run.engine.wheelDown(7, at: CGPoint(x: 200, y: 160), time: run.now))
    }

    func testUpOnTheIPhoneIsUpOnTheIPad() {
        let run = Run()
        run.down(1, 100, 500)
        run.drag([1: CGPoint(x: 100, y: 500)], dx: 60, dy: -120)
        let first = run.frames.first!.contacts[0]!, last = run.frames.last!.contacts[0]!
        XCTAssertGreaterThan(last.y, first.y)
        XCTAssertGreaterThan(last.x, first.x)
    }

    func testScrollingFingersKeepTheirDistance() {
        let run = Run()
        let start = [1: CGPoint(x: 150, y: 700), 2: CGPoint(x: 250, y: 700)]
        start.forEach { run.down($0.key, $0.value.x, $0.value.y) }
        run.drag(start, dy: -600)
        for frame in run.frames {
            let c = frame.contacts.compactMap { $0 }
            XCTAssertEqual(Int(c[0].y), Int(c[1].y), accuracy: 1)
            XCTAssertEqual(abs(Int(c[0].x) - Int(c[1].x)), 420, accuracy: 3)
        }
    }

    func testEverythingIsTranslated() throws {
        let path = try XCTUnwrap(Bundle.main.path(forResource: "es", ofType: "lproj"))
        let spanish = try XCTUnwrap(Bundle(path: path))
        XCTAssertEqual(spanish.localizedString(forKey: "Right click", value: nil, table: nil), "Clic derecho")
    }

    func testSlowMovementIsEven() {
        let run = Run()
        run.down(1, 50, 400)
        run.drag([1: CGPoint(x: 50, y: 400)], dx: 300, frames: 200)
        let x = run.frames.suffix(120).map { Int($0.contacts[0]!.x) }
        let steps = zip(x.dropFirst(), x).map { $0 - $1 }
        XCTAssertGreaterThanOrEqual(steps.min()!, 5)
        XCTAssertLessThanOrEqual(steps.max()!, 8)
    }
}
