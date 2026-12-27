import Combine
import CoreBluetooth
import Foundation
import OpenSABCore

@MainActor
public final class CoreBluetoothScanner: NSObject, ObservableObject {
    @Published public private(set) var isScanning = false
    @Published public private(set) var discoveredDevices: [ScannedDevice] = []
    @Published public private(set) var bluetoothState: CBManagerState = .unknown

    public var includeUnfilteredResults = false

    private var central: CBCentralManager!
    private var peripherals: [String: CBPeripheral] = [:]
    private var pendingConnect: ((Result<CoreBluetoothGattTransport, Error>) -> Void)?
    private var connectingPeripheralId: UUID?

    public override init() {
        super.init()
        self.central = CBCentralManager(delegate: self, queue: .main)
    }

    public func startScan() {
        guard central.state == .poweredOn else { return }
        discoveredDevices.removeAll()
        let services: [CBUUID]? = includeUnfilteredResults
            ? nil
            : SabGattUuids.allScanServiceUuids.map { CBUUID(string: $0) }
        central.scanForPeripherals(
            withServices: services,
            options: [CBCentralManagerScanOptionAllowDuplicatesKey: true]
        )
        isScanning = true
    }

    public func stopScan() {
        central.stopScan()
        isScanning = false
    }

    public func connect(deviceId: String) async throws -> CoreBluetoothGattTransport {
        guard let uuid = UUID(uuidString: deviceId), let peripheral = peripherals[deviceId] ?? central.retrievePeripherals(withIdentifiers: [uuid]).first else {
            throw GattError.operationFailed("Peripheral \(deviceId) not found")
        }
        stopScan()
        connectingPeripheralId = peripheral.identifier

        return try await withCheckedThrowingContinuation { continuation in
            self.pendingConnect = { result in
                continuation.resume(with: result)
            }
            central.connect(peripheral, options: nil)
        }
    }
}

extension CoreBluetoothScanner: CBCentralManagerDelegate {
    public nonisolated func centralManagerDidUpdateState(_ central: CBCentralManager) {
        Task { @MainActor in
            self.bluetoothState = central.state
            if central.state != .poweredOn {
                self.isScanning = false
            }
        }
    }

    public nonisolated func centralManager(
        _ central: CBCentralManager,
        didDiscover peripheral: CBPeripheral,
        advertisementData: [String: Any],
        rssi RSSI: NSNumber
    ) {
        let id = peripheral.identifier.uuidString
        let name = (advertisementData[CBAdvertisementDataLocalNameKey] as? String) ?? peripheral.name ?? "Unknown BLE"
        let serviceUuids = (advertisementData[CBAdvertisementDataServiceUUIDsKey] as? [CBUUID]) ?? []
        let sabSet = Set(SabGattUuids.allScanServiceUuids.map { CBUUID(string: $0) })
        let compatible = serviceUuids.contains(where: { sabSet.contains($0) })

        Task { @MainActor in
            self.peripherals[id] = peripheral
            let item = ScannedDevice(id: id, name: name, rssi: RSSI.intValue, isSabCompatible: compatible)
            if let idx = self.discoveredDevices.firstIndex(where: { $0.id == id }) {
                self.discoveredDevices[idx] = item
            } else {
                self.discoveredDevices.append(item)
            }
        }
    }

    public nonisolated func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        Task { @MainActor in
            guard self.connectingPeripheralId == peripheral.identifier, let cb = self.pendingConnect else { return }
            self.pendingConnect = nil
            self.connectingPeripheralId = nil
            let transport = CoreBluetoothGattTransport(central: central, peripheral: peripheral)
            Task {
                do {
                    try await transport.discoverAll()
                    cb(.success(transport))
                } catch {
                    cb(.failure(error))
                }
            }
        }
    }

    public nonisolated func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) {
        Task { @MainActor in
            guard self.connectingPeripheralId == peripheral.identifier, let cb = self.pendingConnect else { return }
            self.pendingConnect = nil
            self.connectingPeripheralId = nil
            cb(.failure(error ?? GattError.operationFailed("Failed to connect")))
        }
    }

    public nonisolated func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
        NotificationCenter.default.post(name: .openSabPeripheralDisconnected, object: peripheral.identifier)
    }
}

extension Notification.Name {
    static let openSabPeripheralDisconnected = Notification.Name("OpenSABPeripheralDisconnected")
}

public final class CoreBluetoothGattTransport: NSObject, GattTransport, @unchecked Sendable {
    public let deviceId: String
    public private(set) var isConnected = true

    private let central: CBCentralManager
    private let peripheral: CBPeripheral
    private var characteristics: [String: CBCharacteristic] = [:]
    private var discoveryContinuation: CheckedContinuation<Void, Error>?
    private var readContinuations: [String: CheckedContinuation<Data, Error>] = [:]
    private var writeContinuations: [String: CheckedContinuation<Void, Error>] = [:]
    private var notifyStateContinuations: [String: CheckedContinuation<Void, Error>] = [:]
    private var notificationContinuations: [String: AsyncStream<Data>.Continuation] = [:]
    private var connContinuation: AsyncStream<BleConnectionState>.Continuation?
    private let lock = NSLock()

    public lazy var connectionStateStream: AsyncStream<BleConnectionState> = {
        AsyncStream { cont in
            self.connContinuation = cont
            cont.yield(.connected)
        }
    }()

    public init(central: CBCentralManager, peripheral: CBPeripheral) {
        self.central = central
        self.peripheral = peripheral
        self.deviceId = peripheral.identifier.uuidString
        super.init()
        self.peripheral.delegate = self
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleDisconnectNotification(_:)),
            name: .openSabPeripheralDisconnected,
            object: peripheral.identifier
        )
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    @objc private func handleDisconnectNotification(_ note: Notification) {
        isConnected = false
        connContinuation?.yield(.disconnected)
        connContinuation?.finish()
    }

    public func discoverAll() async throws {
        try await withCheckedThrowingContinuation { (cont: CheckedContinuation<Void, Error>) in
            lock.lock()
            discoveryContinuation = cont
            lock.unlock()
            peripheral.discoverServices(nil)
        }
    }

    public func readCharacteristic(serviceUuid: String, characteristicUuid: String) async throws -> Data {
        let char = try resolveCharacteristic(characteristicUuid)
        let key = char.uuid.uuidString.lowercased()
        return try await withCheckedThrowingContinuation { cont in
            lock.lock()
            readContinuations[key] = cont
            lock.unlock()
            peripheral.readValue(for: char)
        }
    }

    public func writeCharacteristic(
        serviceUuid: String,
        characteristicUuid: String,
        payload: Data,
        withResponse: Bool
    ) async throws {
        let char = try resolveCharacteristic(characteristicUuid)
        let writeType: CBCharacteristicWriteType = withResponse ? .withResponse : .withoutResponse
        if !withResponse {
            peripheral.writeValue(payload, for: char, type: writeType)
            return
        }
        let key = char.uuid.uuidString.lowercased()
        try await withCheckedThrowingContinuation { (cont: CheckedContinuation<Void, Error>) in
            lock.lock()
            writeContinuations[key] = cont
            lock.unlock()
            peripheral.writeValue(payload, for: char, type: writeType)
        }
    }

    public func subscribeNotifications(serviceUuid: String, characteristicUuid: String) async throws -> AsyncStream<Data> {
        let char = try resolveCharacteristic(characteristicUuid)
        let key = char.uuid.uuidString.lowercased()
        let stream = AsyncStream<Data> { cont in
            lock.lock()
            notificationContinuations[key] = cont
            lock.unlock()
        }
        try await withCheckedThrowingContinuation { (cont: CheckedContinuation<Void, Error>) in
            lock.lock()
            notifyStateContinuations[key] = cont
            lock.unlock()
            peripheral.setNotifyValue(true, for: char)
        }
        return stream
    }

    public func disconnect() async {
        isConnected = false
        central.cancelPeripheralConnection(peripheral)
        connContinuation?.yield(.disconnected)
        connContinuation?.finish()
    }

    private func resolveCharacteristic(_ uuid: String) throws -> CBCharacteristic {
        guard isConnected else { throw GattError.notConnected }
        let key = CBUUID(string: uuid).uuidString.lowercased()
        lock.lock()
        let found = characteristics[key]
        lock.unlock()
        guard let found else { throw GattError.characteristicNotFound(uuid) }
        return found
    }
}

extension CoreBluetoothGattTransport: CBPeripheralDelegate {
    public func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        if let error {
            lock.lock()
            let cont = discoveryContinuation
            discoveryContinuation = nil
            lock.unlock()
            cont?.resume(throwing: error)
            return
        }
        guard let services = peripheral.services, !services.isEmpty else {
            lock.lock()
            let cont = discoveryContinuation
            discoveryContinuation = nil
            lock.unlock()
            cont?.resume()
            return
        }
        for service in services {
            peripheral.discoverCharacteristics(nil, for: service)
        }
    }

    public func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        lock.lock()
        if let chars = service.characteristics {
            for c in chars {
                characteristics[c.uuid.uuidString.lowercased()] = c
            }
        }
        let allDiscovered = peripheral.services?.allSatisfy { $0.characteristics != nil } ?? true
        let cont = allDiscovered ? discoveryContinuation : nil
        if allDiscovered { discoveryContinuation = nil }
        lock.unlock()
        if let error {
            cont?.resume(throwing: error)
        } else {
            cont?.resume()
        }
    }

    public func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        let key = characteristic.uuid.uuidString.lowercased()
        lock.lock()
        let readCont = readContinuations.removeValue(forKey: key)
        let notifCont = notificationContinuations[key]
        lock.unlock()

        if let readCont {
            if let error {
                readCont.resume(throwing: error)
            } else {
                readCont.resume(returning: characteristic.value ?? Data())
            }
            return
        }

        if error == nil, let value = characteristic.value {
            notifCont?.yield(value)
        }
    }

    public func peripheral(_ peripheral: CBPeripheral, didWriteValueFor characteristic: CBCharacteristic, error: Error?) {
        let key = characteristic.uuid.uuidString.lowercased()
        lock.lock()
        let cont = writeContinuations.removeValue(forKey: key)
        lock.unlock()
        if let error {
            cont?.resume(throwing: error)
        } else {
            cont?.resume()
        }
    }

    public func peripheral(_ peripheral: CBPeripheral, didUpdateNotificationStateFor characteristic: CBCharacteristic, error: Error?) {
        let key = characteristic.uuid.uuidString.lowercased()
        lock.lock()
        let cont = notifyStateContinuations.removeValue(forKey: key)
        lock.unlock()
        if let error {
            cont?.resume(throwing: error)
        } else {
            cont?.resume()
        }
    }
}
