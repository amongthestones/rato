import CoreBluetooth

enum GATT {
    /// iOS refuses to publish short IDs such as "1812" but accepts the same ID written in full.
    static func full(_ short: String) -> CBUUID {
        CBUUID(string: "0000\(short)-0000-1000-8000-00805F9B34FB")
    }

    static let hid = full("1812")
    /// The short form is allowed in advertisements, and only the short form fits there.
    static let hidAdvertised = CBUUID(string: "1812")
    static let hidInformation = full("2A4A")
    static let reportMap = full("2A4B")
    static let controlPoint = full("2A4C")
    static let report = full("2A4D")
    static let protocolMode = full("2A4E")
    static let reportReference = full("2908")

    static let deviceInformation = full("180A")
    static let manufacturer = full("2A29")
    static let pnpID = full("2A50")

    /// Rato's own service. The iPad app looks for it and reads it to start pairing.
    static let pairing = CBUUID(string: "5B0C3A52-7C1E-4E0B-9B5F-2D6A4C0E1F10")
    static let pairingToken = CBUUID(string: "5B0C3A53-7C1E-4E0B-9B5F-2D6A4C0E1F10")
}
