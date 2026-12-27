import Foundation

public enum BleConnectionState: Equatable, Sendable {
    case disconnected
    case connecting
    case connected
}

public struct ScannedDevice: Identifiable, Equatable, Sendable {
    public let id: String
    public let name: String
    public let rssi: Int
    public let isSabCompatible: Bool

    public init(id: String, name: String, rssi: Int, isSabCompatible: Bool) {
        self.id = id
        self.name = name
        self.rssi = rssi
        self.isSabCompatible = isSabCompatible
    }
}

public enum GattError: Error, LocalizedError, Equatable {
    case notConnected
    case serviceNotFound(String)
    case characteristicNotFound(String)
    case operationFailed(String)
    case timeout(String)

    public var errorDescription: String? {
        switch self {
        case .notConnected: return "Bluetooth peripheral is not connected"
        case .serviceNotFound(let uuid): return "GATT service not found: \(uuid)"
        case .characteristicNotFound(let uuid): return "GATT characteristic not found: \(uuid)"
        case .operationFailed(let msg): return "GATT operation failed: \(msg)"
        case .timeout(let msg): return "GATT operation timed out: \(msg)"
        }
    }
}

/// Platform-agnostic BLE GATT transport implemented by CoreBluetooth on iOS and mocks in tests.
public protocol GattTransport: AnyObject, Sendable {
    var deviceId: String { get }
    var isConnected: Bool { get }
    var connectionStateStream: AsyncStream<BleConnectionState> { get }

    func readCharacteristic(serviceUuid: String, characteristicUuid: String) async throws -> Data
    func writeCharacteristic(
        serviceUuid: String,
        characteristicUuid: String,
        payload: Data,
        withResponse: Bool
    ) async throws
    func subscribeNotifications(
        serviceUuid: String,
        characteristicUuid: String
    ) async throws -> AsyncStream<Data>
    func disconnect() async
}

public protocol SessionKeyStore: Sendable {
    func getSessionKey(for deviceId: String) -> Data?
    func saveSessionKey(_ key: Data, for deviceId: String)
    func removeSessionKey(for deviceId: String)
}

public final class InMemorySessionKeyStore: SessionKeyStore, @unchecked Sendable {
    private var storage: [String: Data] = [:]
    private let lock = NSLock()

    public init() {}

    public func getSessionKey(for deviceId: String) -> Data? {
        lock.lock()
        defer { lock.unlock() }
        return storage[deviceId]
    }

    public func saveSessionKey(_ key: Data, for deviceId: String) {
        lock.lock()
        defer { lock.unlock() }
        storage[deviceId] = key
    }

    public func removeSessionKey(for deviceId: String) {
        lock.lock()
        defer { lock.unlock() }
        storage.removeValue(forKey: deviceId)
    }
}
