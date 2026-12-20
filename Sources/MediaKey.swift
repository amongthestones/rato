import Foundation

/// Raw values are bit positions in the keyboard report's media field.
enum MediaKey: Int {
    case home = 0, search, screenKeyboard, previous, playPause, next, mute, volumeDown, volumeUp

    /// The first six bytes are the keyboard's keys, which Rato never presses.
    var report: Data {
        let bits = UInt16(1) << rawValue
        return Data([0, 0, 0, 0, 0, 0, UInt8(bits & 0xFF), UInt8(bits >> 8)])
    }

    static let released = Data(count: 8)
}
