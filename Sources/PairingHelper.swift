import CoreBluetooth
import Observation

/// iPad side: finds the iPhone and reads a protected value, which starts pairing.
/// Needed when both devices share an Apple Account, because iPadOS then leaves the iPhone
/// out of Settings > Bluetooth. After pairing, iPadOS runs the trackpad by itself.
@Observable
final class PairingHelper: NSObject, CBCentralManagerDelegate, CBPeripheralDelegate {
    enum Step: Equatable {
        case idle, searching, pairing, paired
        case failed(String)
    }

    private(set) var step = Step.idle
    @ObservationIgnored private var manager: CBCentralManager?
    @ObservationIgnored private var phone: CBPeripheral?
    @ObservationIgnored private var timeout: Timer?

    #if DEBUG
    func demo() { step = .paired }
    #endif

    func begin() {
        cancel()
        step = .searching
        if let manager { centralManagerDidUpdateState(manager) } else {
            manager = CBCentralManager(delegate: self, queue: .main)
        }
        timeout = Timer.scheduledTimer(withTimeInterval: 45, repeats: false) { [weak self] _ in
            self?.fail(String(localized: "No iPhone found. Open Rato on the iPhone, keep it next to the iPad, and try again."))
        }
    }

    private func cancel() {
        timeout?.invalidate()
        if manager?.state == .poweredOn { manager?.stopScan() }
        if let phone { manager?.cancelPeripheralConnection(phone) }
        phone = nil
    }

    private func fail(_ message: String) {
        cancel()
        step = .failed(message)
    }

    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        guard step == .searching else { return }
        switch central.state {
        case .poweredOn:
            if let known = central.retrieveConnectedPeripherals(withServices: [GATT.pairing]).first {
                connect(known)
            } else {
                central.scanForPeripherals(withServices: [GATT.pairing])
            }
        case .poweredOff: fail(String(localized: "Bluetooth is off. Turn it on in Control Center and try again."))
        case .unauthorized: fail(String(localized: "Rato can't use Bluetooth. Allow it in Settings > Apps > Rato."))
        case .unsupported: fail(String(localized: "This device has no Bluetooth that Rato can use."))
        default: break
        }
    }

    func centralManager(_ central: CBCentralManager, didDiscover peripheral: CBPeripheral,
                        advertisementData: [String: Any], rssi: NSNumber) {
        if phone == nil { connect(peripheral) }
    }

    private func connect(_ peripheral: CBPeripheral) {
        manager?.stopScan()
        phone = peripheral
        peripheral.delegate = self
        step = .pairing
        manager?.connect(peripheral)
    }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        peripheral.discoverServices([GATT.pairing])
    }

    func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) {
        fail(String(localized: "The iPhone didn't answer. Close Rato on the iPhone, open it again, and try again."))
    }

    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
        if step == .pairing { fail(String(localized: "The connection dropped. Try again.")) }
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        guard let service = peripheral.services?.first else {
            return fail(String(localized: "The iPad sees the iPhone but not Rato. Close Rato on the iPhone, open it again, and try again."))
        }
        peripheral.discoverCharacteristics([GATT.pairingToken], for: service)
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        service.characteristics?.first.map(peripheral.readValue)
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        if error != nil {
            return fail(String(localized: "Pairing didn't finish. In Settings > Bluetooth, forget this iPhone if it's listed, then try again."))
        }
        timeout?.invalidate()
        step = .paired
    }
}
