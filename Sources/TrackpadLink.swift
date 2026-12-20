import CoreBluetooth
import Observation
import UIKit

/// iPhone side: publishes the keyboard and trackpad, and keeps the link to one iPad.
@Observable
final class TrackpadLink: NSObject {
    enum Status: Equatable {
        case starting
        case bluetoothOff
        case notAllowed
        case unsupported
        case failed(String)
        case stopped
        case waiting
        case connecting(String)
        case connected
    }

    struct Nearby: Identifiable, Equatable {
        let id: UUID
        var name: String
        var looksLikeIPad: Bool { name.localizedCaseInsensitiveContains("ipad") }
    }

    private(set) var status = Status.starting
    private(set) var nearby: [Nearby] = []
    private(set) var hostName = UserDefaults.standard.string(forKey: "hostName")

    @ObservationIgnored private var peripheralManager: CBPeripheralManager?
    @ObservationIgnored private var centralManager: CBCentralManager?
    @ObservationIgnored private var found: [UUID: CBPeripheral] = [:]
    @ObservationIgnored private var dialed: CBPeripheral?
    @ObservationIgnored private var host: CBCentral?

    @ObservationIgnored private var toPublish: [CBMutableService] = []
    @ObservationIgnored private var keyboardInput: CBMutableCharacteristic?
    @ObservationIgnored private var trackpadInput: CBMutableCharacteristic?
    @ObservationIgnored private var queue = ReportQueue()
    /// Surface on, 60 reports per second. The iPad clears the first bit when it sleeps.
    @ObservationIgnored private var feature = TrackpadLink.surfaceOn
    private static let surfaceOn = Data([1 | 60 << 1, 0])

    @ObservationIgnored private var retry: Timer?
    @ObservationIgnored private var retryDelay = 8.0
    @ObservationIgnored private var lastActivity = Date.distantPast
    @ObservationIgnored private var isForeground = true
    @ObservationIgnored private var wantsScan = false

    private var hostID: UUID? {
        get { UserDefaults.standard.string(forKey: "hostID").flatMap(UUID.init) }
        set { UserDefaults.standard.set(newValue?.uuidString, forKey: "hostID") }
    }

    // MARK: Commands

    func start() {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-demoConnected") {
            hostName = "iPad"
            status = .connected
            return
        }
        #endif
        guard peripheralManager == nil else { return }
        peripheralManager = CBPeripheralManager(delegate: self, queue: .main)
        centralManager = CBCentralManager(delegate: self, queue: .main)
    }

    /// Only after a real trip to the background. The pairing alert also makes the app inactive,
    /// and publishing again at that moment would break the pairing.
    func enterForeground() {
        guard !isForeground else { return }
        isForeground = true
        connectAgain()
    }

    private func connectAgain() {
        retryDelay = 8
        guard host == nil, status != .stopped, peripheralManager?.state == .poweredOn else { return }
        publish()
        dialRememberedIPad()
    }

    func enterBackground() {
        isForeground = false
        retry?.invalidate()
        stopScan()
    }

    /// Gives the iPad its on-screen keyboard back, because it stops seeing a hardware keyboard.
    func disconnect() {
        dropLink()
        status = .stopped
    }

    func reconnect() {
        status = .waiting
        connectAgain()
    }

    func forget() {
        disconnect()
        hostID = nil
        hostName = nil
        UserDefaults.standard.removeObject(forKey: "hostName")
        reconnect()
    }

    func scan() {
        wantsScan = true
        guard let centralManager, centralManager.state == .poweredOn else { return }
        nearby = []
        centralManager.scanForPeripherals(withServices: nil)
    }

    func stopScan() {
        wantsScan = false
        if centralManager?.state == .poweredOn { centralManager?.stopScan() }
    }

    func connect(to device: Nearby) {
        guard let target = found[device.id] else { return }
        stopScan()
        dropLink()
        hostName = device.name
        status = .connecting(device.name)
        publish()
        dial(target)
    }

    // MARK: Input

    func send(_ frame: TouchFrame) {
        var frame = frame
        // With the surface switched off, Apple's rules allow button clicks only
        if feature[0] & 1 == 0 { frame.contacts = TouchFrame.empty.contacts }
        enqueue(.touch(frame))
    }

    func press(_ key: MediaKey) {
        enqueue(.media(key.report))
        enqueue(.media(MediaKey.released))
    }

    private func enqueue(_ report: ReportQueue.Report) {
        guard host != nil else { return }
        queue.add(report)
        flush()
    }

    private func flush() {
        guard let host, let manager = peripheralManager,
              let keyboardInput, let trackpadInput else { return }
        queue.drain { report in
            switch report {
            case .media(let data):
                manager.updateValue(data, for: keyboardInput, onSubscribedCentrals: [host])
            case .touch(let frame):
                manager.updateValue(frame.data, for: trackpadInput, onSubscribedCentrals: [host])
            }
        }
    }

    // MARK: Publishing

    private func publish() {
        guard let manager = peripheralManager, manager.state == .poweredOn else { return }
        retry?.invalidate()
        manager.stopAdvertising()
        manager.removeAllServices()
        feature = Self.surfaceOn
        toPublish = makeServices()
        if case .connecting = status {} else { status = .waiting }
        manager.add(toPublish.removeFirst())
    }

    private func makeServices() -> [CBMutableService] {
        // Encryption is what makes the iPad ask to pair
        func readOnly(_ id: CBUUID, _ value: Data, encrypted: Bool = true) -> CBMutableCharacteristic {
            CBMutableCharacteristic(type: id, properties: .read, value: value,
                                    permissions: encrypted ? .readEncryptionRequired : .readable)
        }
        func report(_ id: UInt8, kind: UInt8, _ properties: CBCharacteristicProperties) -> CBMutableCharacteristic {
            let writable = properties.contains(.write)
            let c = CBMutableCharacteristic(
                type: GATT.report, properties: properties, value: nil,
                permissions: writable ? [.readEncryptionRequired, .writeEncryptionRequired] : .readEncryptionRequired)
            // Apple's docs don't list this descriptor, but iPadOS never subscribes without it
            c.descriptors = [CBMutableDescriptor(type: GATT.reportReference, value: Data([id, kind]))]
            return c
        }
        let keyboardIn = report(HIDDescriptor.keyboardID, kind: 1, [.read, .notifyEncryptionRequired])
        let keyboardOut = report(HIDDescriptor.keyboardID, kind: 2, [.read, .write, .writeWithoutResponse])
        let trackpadIn = report(HIDDescriptor.trackpadID, kind: 1, [.read, .notifyEncryptionRequired])
        let trackpadFeature = report(HIDDescriptor.trackpadID, kind: 3, [.read, .write])
        keyboardInput = keyboardIn
        trackpadInput = trackpadIn

        let hid = CBMutableService(type: GATT.hid, primary: true)
        hid.characteristics = [
            readOnly(GATT.hidInformation, Data([0x11, 0x01, 0x00, 0x02])),
            readOnly(GATT.reportMap, HIDDescriptor.map),
            CBMutableCharacteristic(type: GATT.controlPoint, properties: .writeWithoutResponse,
                                    value: nil, permissions: .writeEncryptionRequired),
            CBMutableCharacteristic(type: GATT.protocolMode, properties: [.read, .writeWithoutResponse],
                                    value: nil, permissions: [.readEncryptionRequired, .writeEncryptionRequired]),
            keyboardIn, keyboardOut, trackpadIn, trackpadFeature,
        ]

        let info = CBMutableService(type: GATT.deviceInformation, primary: true)
        info.characteristics = [
            readOnly(GATT.manufacturer, Data("Rato".utf8), encrypted: false),
            // Vendor 0xFFFF is a placeholder; Apple forbids using its own ID
            readOnly(GATT.pnpID, Data([0x01, 0xFF, 0xFF, 0x01, 0x00, 0x01, 0x00]), encrypted: false),
        ]

        let pairing = CBMutableService(type: GATT.pairing, primary: true)
        pairing.characteristics = [readOnly(GATT.pairingToken, Data([1]))]
        return [hid, info, pairing]
    }

    private func advertise() {
        guard host == nil, let manager = peripheralManager, !manager.isAdvertising else { return }
        manager.startAdvertising([
            CBAdvertisementDataLocalNameKey: "Rato",
            CBAdvertisementDataServiceUUIDsKey: [GATT.hidAdvertised, GATT.pairing],
        ])
        scheduleRetry()
    }

    /// An iPad that already knows this iPhone can hold an old list of its services.
    /// Publishing again makes it look again.
    private func scheduleRetry() {
        retry?.invalidate()
        guard isForeground else { return }
        retry = Timer.scheduledTimer(withTimeInterval: retryDelay, repeats: false) { [weak self] _ in
            guard let self, self.host == nil, self.isForeground else { return }
            // Don't pull the services away while the pairing alert is up
            if UIApplication.shared.applicationState != .active
                || Date().timeIntervalSince(self.lastActivity) < 15 { return self.scheduleRetry() }
            self.retryDelay = min(self.retryDelay * 2, 120)
            self.publish()
        }
    }

    // MARK: Link

    private func dialRememberedIPad() {
        guard let centralManager, centralManager.state == .poweredOn, host == nil, let hostID,
              let known = centralManager.retrievePeripherals(withIdentifiers: [hostID]).first else { return }
        dial(known)
    }

    private func dial(_ peripheral: CBPeripheral) {
        dialed = peripheral
        peripheral.delegate = self
        centralManager?.connect(peripheral)
    }

    private func dropLink() {
        retry?.invalidate()
        if let dialed { centralManager?.cancelPeripheralConnection(dialed) }
        dialed = nil
        hostLeft()
        if peripheralManager?.state == .poweredOn {
            peripheralManager?.stopAdvertising()
            peripheralManager?.removeAllServices()
        }
    }

    private func hostLeft() {
        host = nil
        queue.clear()
        feature = Self.surfaceOn
    }

    private func hostArrived(_ central: CBCentral) {
        host = central
        hostID = central.identifier
        let name = found[central.identifier]?.name ?? dialed?.name ?? hostName ?? "iPad"
        hostName = name
        UserDefaults.standard.set(name, forKey: "hostName")
        retry?.invalidate()
        retryDelay = 8
        peripheralManager?.stopAdvertising()
        stopScan()
        queue.clear()
        status = .connected
        // Some hosts wait for a first report before they use the device
        enqueue(.media(MediaKey.released))
        enqueue(.touch(.empty))
    }
}

// MARK: - Serving the iPad

extension TrackpadLink: CBPeripheralManagerDelegate {
    func peripheralManagerDidUpdateState(_ manager: CBPeripheralManager) {
        switch manager.state {
        case .poweredOn:
            if status != .stopped { publish(); dialRememberedIPad() }
        case .poweredOff: hostLeft(); status = .bluetoothOff
        case .unauthorized: hostLeft(); status = .notAllowed
        case .unsupported: status = .unsupported
        default: hostLeft(); status = .starting
        }
    }

    func peripheralManager(_ manager: CBPeripheralManager, didAdd service: CBService, error: Error?) {
        if let error {
            status = .failed(error.localizedDescription)
            return
        }
        if toPublish.isEmpty { advertise() } else { manager.add(toPublish.removeFirst()) }
    }

    func peripheralManagerDidStartAdvertising(_ manager: CBPeripheralManager, error: Error?) {
        if let error, (error as? CBError)?.code != .alreadyAdvertising {
            status = .failed(error.localizedDescription)
        }
    }

    func peripheralManager(_ manager: CBPeripheralManager, central: CBCentral,
                           didSubscribeTo characteristic: CBCharacteristic) {
        lastActivity = Date()
        guard characteristic === trackpadInput, host == nil, status != .stopped else { return }
        manager.setDesiredConnectionLatency(.low, for: central)
        hostArrived(central)
    }

    func peripheralManager(_ manager: CBPeripheralManager, central: CBCentral,
                           didUnsubscribeFrom characteristic: CBCharacteristic) {
        guard characteristic === trackpadInput, central.identifier == host?.identifier else { return }
        hostLeft()
        status = .waiting
        advertise()
        dialRememberedIPad()
    }

    func peripheralManager(_ manager: CBPeripheralManager, didReceiveRead request: CBATTRequest) {
        lastActivity = Date()
        guard let value = currentValue(of: request.characteristic) else {
            return manager.respond(to: request, withResult: .attributeNotFound)
        }
        guard request.offset <= value.count else {
            return manager.respond(to: request, withResult: .invalidOffset)
        }
        request.value = value.subdata(in: request.offset..<value.count)
        manager.respond(to: request, withResult: .success)
    }

    private func currentValue(of c: CBCharacteristic) -> Data? {
        if c === keyboardInput { return MediaKey.released }
        if c === trackpadInput { return TouchFrame.empty.data }
        if c.uuid == GATT.protocolMode { return Data([1]) }
        guard c.uuid == GATT.report else { return nil }
        return isFeature(c) ? feature : Data([0])
    }

    private func isFeature(_ c: CBCharacteristic) -> Bool {
        (c.descriptors?.first?.value as? Data)?.last == 3
    }

    func peripheralManager(_ manager: CBPeripheralManager, didReceiveWrite requests: [CBATTRequest]) {
        lastActivity = Date()
        for request in requests where isFeature(request.characteristic) {
            if let value = request.value, value.count == 2 { feature = Data(value) }
        }
        if let first = requests.first { manager.respond(to: first, withResult: .success) }
    }

    func peripheralManagerIsReady(toUpdateSubscribers manager: CBPeripheralManager) { flush() }
}

// MARK: - Reaching out to the iPad

extension TrackpadLink: CBCentralManagerDelegate, CBPeripheralDelegate {
    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        guard central.state == .poweredOn else { return }
        if wantsScan { scan() }
        if status != .stopped { dialRememberedIPad() }
    }

    func centralManager(_ central: CBCentralManager, didDiscover peripheral: CBPeripheral,
                        advertisementData: [String: Any], rssi: NSNumber) {
        guard advertisementData[CBAdvertisementDataIsConnectable] as? Bool == true,
              let name = peripheral.name, !name.isEmpty else { return }
        found[peripheral.identifier] = peripheral
        let device = Nearby(id: peripheral.identifier, name: name)
        if let i = nearby.firstIndex(where: { $0.id == device.id }) {
            if nearby[i] != device { nearby[i] = device }
        } else {
            nearby.append(device)
        }
    }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        guard host == nil else { return }
        lastActivity = Date()
        peripheral.discoverServices([CBUUID(string: "1805"), CBUUID(string: "180F")])
    }

    func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) {
        if host == nil, status != .stopped { status = .waiting }
    }

    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
        guard peripheral == dialed, status != .stopped else { return }
        if host == nil { status = .waiting }
        dial(peripheral)
    }

    // The iPad protects its clock and battery values, so reading one starts pairing
    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        peripheral.services?.forEach {
            peripheral.discoverCharacteristics([CBUUID(string: "2A2B"), CBUUID(string: "2A19")], for: $0)
        }
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        service.characteristics?.forEach(peripheral.readValue)
    }
}
