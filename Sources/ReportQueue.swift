import Foundation

/// Reports waiting for room in the Bluetooth buffer.
struct ReportQueue {
    enum Report: Equatable {
        case media(Data)
        case touch(TouchFrame)
    }

    private(set) var pending: [Report] = []

    /// Stale movement is replaced to keep lag down. Lifts, clicks and media keys are never dropped,
    /// because a lost key-up would repeat forever on the iPad.
    mutating func add(_ report: Report) {
        if case .touch(let new) = report, case .touch(let old)? = pending.last, new.isSameGesture(as: old) {
            pending[pending.count - 1] = report
        } else {
            pending.append(report)
        }
    }

    mutating func drain(_ send: (Report) -> Bool) {
        while let first = pending.first, send(first) { pending.removeFirst() }
    }

    mutating func clear() { pending.removeAll() }
}
