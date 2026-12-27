import Foundation
import Security
import Testing
@testable import OpenSABCore

@Suite("SAB Session Pipeline")
struct SabSessionTests {
    @Test func fullSessionPipelineAndHandlebarEvents() async throws {
        let btu = MockBtuTransport(deviceId: "SCOOTER-01")
        let keyStore = InMemorySessionKeyStore()
        let coordinator = SabSessionCoordinator(
            keyStore: keyStore,
            assignmentTimeoutSeconds: 0.2,
            receiptTimeoutSeconds: 1.0
        )

        let collector = EventCollector()
        coordinator.onHandlebarEvent = { collector.append($0) }

        let connectedState = try await coordinator.connect(
            transport: btu,
            clusterDisplay: .color,
            sabModeRetryCount: 2,
            keepaliveIntervalSeconds: 60.0
        )

        #expect(connectedState.step == .connected)
        #expect(connectedState.vehicle?.displayName == "Honda 0536")
        #expect(connectedState.vehicle?.firmwareVersion?.versionString == "01.09")
        #expect(connectedState.assignmentReport?.accepted == 27)
        #expect(connectedState.dashboardMode == .sabMode)
        #expect(keyStore.getSessionKey(for: "SCOOTER-01") != nil)

        let menu = ClusterMenuEngine()
        let receipt = try await coordinator.sendFrame(menu.buildFrame(requestId: coordinator.nextRequestId()))
        #expect(receipt.isSuccess)

        btu.emitFunctionNotification(Data([0x04]))
        for _ in 0..<50 {
            if collector.snapshot().contains(where: {
                if case .buttonPressed(functionId: .select, _, _) = $0 { return true }
                return false
            }) {
                break
            }
            try await Task.sleep(nanoseconds: 10_000_000)
        }
        #expect(collector.snapshot().contains {
            if case .buttonPressed(functionId: .select, _, _) = $0 { return true }
            return false
        })

        await coordinator.disconnect()
    }

    @Test func staleSessionKeyTriggersRecoveryHandshake() async throws {
        let btu = MockBtuTransport(deviceId: "SCOOTER-02", startSecured: true)
        let keyStore = InMemorySessionKeyStore()
        keyStore.saveSessionKey(Data(repeating: 0xAA, count: 16), for: "SCOOTER-02")

        let coordinator = SabSessionCoordinator(
            keyStore: keyStore,
            assignmentTimeoutSeconds: 0.2,
            receiptTimeoutSeconds: 1.0
        )
        let state = try await coordinator.connect(
            transport: btu,
            sabModeRetryCount: 1,
            keepaliveIntervalSeconds: 60.0
        )
        #expect(state.step == .connected)
        #expect(keyStore.getSessionKey(for: "SCOOTER-02") == btu.sessionAesKey)
        await coordinator.disconnect()
    }
}

private final class MockBtuTransport: GattTransport, @unchecked Sendable {
    let deviceId: String
    private(set) var isConnected = true
    let sessionAesKey = Data([1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16])

    private var isSecured: Bool
    private var lastSecurityResponse = Data()
    private var assignmentCont: AsyncStream<Data>.Continuation?
    private var dataCommCont: AsyncStream<Data>.Continuation?
    private var functionCont: AsyncStream<Data>.Continuation?
    private var connCont: AsyncStream<BleConnectionState>.Continuation?

    lazy var connectionStateStream: AsyncStream<BleConnectionState> = {
        AsyncStream { cont in
            self.connCont = cont
            cont.yield(.connected)
        }
    }()

    init(deviceId: String, startSecured: Bool = false) {
        self.deviceId = deviceId
        self.isSecured = startSecured
    }

    func emitFunctionNotification(_ data: Data) {
        functionCont?.yield(data)
    }

    func readCharacteristic(serviceUuid: String, characteristicUuid: String) async throws -> Data {
        switch (serviceUuid, characteristicUuid) {
        case (SabGattUuids.serviceSecurity, SabGattUuids.charSecurityStatus):
            return isSecured ? Data([0x01]) : Data([0x00])
        case (SabGattUuids.serviceSecurity, SabGattUuids.charSecurityDataSource):
            return lastSecurityResponse
        case (SabGattUuids.serviceVehicleInfo, SabGattUuids.charVehicleType):
            return Data([0x01])
        case (SabGattUuids.serviceVehicleInfo, SabGattUuids.charDisplayCapability):
            return Data([0x01, 0x02])
        case (SabGattUuids.serviceVehicleInfo, SabGattUuids.charSwitchType):
            return Data([0x01])
        case (SabGattUuids.serviceVehicleInfo, SabGattUuids.charCategoryId):
            return Data([0x02])
        case (SabGattUuids.serviceVehicleInfo, SabGattUuids.charSeriesCode):
            return Data([0x36, 0x05])
        case (SabGattUuids.serviceVehicleInfo, SabGattUuids.charDestinationId):
            return Data([0x01])
        case (SabGattUuids.serviceDfu, SabGattUuids.charDfuFirmwareVersion):
            return Data([0x01, 0x09])
        default:
            throw GattError.characteristicNotFound(characteristicUuid)
        }
    }

    func writeCharacteristic(
        serviceUuid: String,
        characteristicUuid: String,
        payload: Data,
        withResponse: Bool
    ) async throws {
        switch (serviceUuid, characteristicUuid) {
        case (SabGattUuids.serviceSecurity, SabGattUuids.charSecurityControlPoint):
            if payload.first == 0x02 && payload.count == 129 {
                let modulus = payload.subdata(in: 1..<129)
                let pubKey = try makePublicKeyFromModulus(modulus)
                var plain = Data(repeating: 0x00, count: 128)
                plain[1] = 0x02
                plain.replaceSubrange(110..<126, with: sessionAesKey)
                plain.replaceSubrange(126..<128, with: Crc16Arc.calculateLe(sessionAesKey))
                lastSecurityResponse = try SabCrypto.rsaEncrypt(publicKey: pubKey, plaintext: plain)
                isSecured = true
            } else if payload.count == 18 {
                let enc = payload.subdata(in: 2..<18)
                if let dec = try? SabCrypto.aesDecryptLenient(key: sessionAesKey, ciphertext: enc),
                   dec.first == 0x03 {
                    let okPlain = Data([0x01, 0x2A, 0x00, 0x00, 0x00])
                    let okEnc = try SabCrypto.aesEncryptPkcs7(key: sessionAesKey, plaintext: okPlain)
                    lastSecurityResponse = Data([0x01, 0x00]) + okEnc
                } else {
                    let failPlain = Data([0x00, 0x00, 0x00, 0x00, 0x00])
                    let failEnc = try SabCrypto.aesEncryptPkcs7(key: Data(repeating: 0xAA, count: 16), plaintext: failPlain)
                    lastSecurityResponse = Data([0x01, 0x00]) + failEnc
                    isSecured = false
                }
            }

        case (SabGattUuids.serviceAssignment, SabGattUuids.charAssignmentControl):
            if payload.count >= 4 {
                assignmentCont?.yield(Data([payload[0], payload[1], payload[2], AssignmentStatus.success.rawValue]))
            }

        case (SabGattUuids.serviceDataComm, SabGattUuids.charDataCommControlPoint):
            guard payload.count >= 2 else { return }
            let cmd = payload[0]
            let reqId = payload[1]
            dataCommCont?.yield(Data([cmd, reqId, ReceiptStatus.success.rawValue]))
            if cmd == CommandId.requestSabMode.rawValue {
                functionCont?.yield(Data([9]))
            }

        default:
            break
        }
    }

    func subscribeNotifications(serviceUuid: String, characteristicUuid: String) async throws -> AsyncStream<Data> {
        AsyncStream { cont in
            switch (serviceUuid, characteristicUuid) {
            case (SabGattUuids.serviceAssignment, SabGattUuids.charAssignmentControl):
                self.assignmentCont = cont
            case (SabGattUuids.serviceDataComm, SabGattUuids.charDataCommControlPoint):
                self.dataCommCont = cont
            case (SabGattUuids.serviceDataComm, SabGattUuids.charFunctionNotification):
                self.functionCont = cont
            default:
                break
            }
        }
    }

    func disconnect() async {
        isConnected = false
        connCont?.yield(.disconnected)
        connCont?.finish()
    }

    private func makePublicKeyFromModulus(_ modulus: Data) throws -> SecKey {
        let modBytes = Data([0x00]) + modulus
        var seqBody = Data()
        seqBody.append(0x02)
        seqBody.append(derLength(modBytes.count))
        seqBody.append(modBytes)
        seqBody.append(contentsOf: [0x02, 0x03, 0x01, 0x00, 0x01])

        var der = Data([0x30])
        der.append(derLength(seqBody.count))
        der.append(seqBody)

        let attrs: [CFString: Any] = [
            kSecAttrKeyType: kSecAttrKeyTypeRSA,
            kSecAttrKeyClass: kSecAttrKeyClassPublic,
            kSecAttrKeySizeInBits: 1024
        ]
        var err: Unmanaged<CFError>?
        guard let key = SecKeyCreateWithData(der as CFData, attrs as CFDictionary, &err) else {
            throw GattError.operationFailed("Mock SecKeyCreateWithData failed")
        }
        return key
    }

    private func derLength(_ len: Int) -> Data {
        if len < 0x80 { return Data([UInt8(len)]) }
        if len <= 0xFF { return Data([0x81, UInt8(len)]) }
        return Data([0x82, UInt8((len >> 8) & 0xFF), UInt8(len & 0xFF)])
    }
}

private final class EventCollector: @unchecked Sendable {
    private var events: [HandlebarEvent] = []
    private let lock = NSLock()

    func append(_ event: HandlebarEvent) {
        lock.lock()
        events.append(event)
        lock.unlock()
    }

    func snapshot() -> [HandlebarEvent] {
        lock.lock()
        defer { lock.unlock() }
        return events
    }
}
