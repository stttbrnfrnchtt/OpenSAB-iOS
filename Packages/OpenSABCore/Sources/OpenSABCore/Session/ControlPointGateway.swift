import Foundation

public enum ControlPointError: Error, LocalizedError, Equatable {
    case notStarted
    case firmwareUpdateBlocked
    case timeout(commandId: UInt8, requestId: Int)
    case rejected(status: ReceiptStatus, errorPosition: Int?)

    public var errorDescription: String? {
        switch self {
        case .notStarted:
            return "ControlPointGateway has not been started"
        case .firmwareUpdateBlocked:
            return "DFU command 0x0B is unconditionally blocked"
        case .timeout(let cmd, let req):
            return String(format: "Receipt timeout on command 0x%02X requestId=%d", cmd, req)
        case .rejected(let status, let pos):
            return "Frame rejected by BTU: status=\(status), errorPosition=\(pos.map(String.init) ?? "none")"
        }
    }
}

/// Owns the Data Communication ControlPoint notification stream and serializes frame writes.
public actor ControlPointGateway {
    private let receiptTimeoutSeconds: TimeInterval
    private var transport: GattTransport?
    private var listenerTask: Task<Void, Never>?
    private var expectedRequest: (commandId: CommandId, requestId: Int)?
    private var bufferedReceipt: Receipt?
    private var pendingWaiter: (commandId: CommandId, requestId: Int, continuation: CheckedContinuation<Receipt?, Never>)?
    private var isDispatching = false
    private var queueWaiters: [CheckedContinuation<Void, Never>] = []

    public init(receiptTimeoutSeconds: TimeInterval = 2.0) {
        self.receiptTimeoutSeconds = receiptTimeoutSeconds
    }

    public func start(transport: GattTransport) async throws {
        stop()
        self.transport = transport
        let stream = try await transport.subscribeNotifications(
            serviceUuid: SabGattUuids.serviceDataComm,
            characteristicUuid: SabGattUuids.charDataCommControlPoint
        )
        listenerTask = Task { [weak self] in
            for await raw in stream {
                guard let self else { break }
                if let receipt = try? ReceiptParser.parse(raw) {
                    await self.handleReceipt(receipt)
                }
            }
        }
    }

    public func stop() {
        listenerTask?.cancel()
        listenerTask = nil
        transport = nil
        expectedRequest = nil
        bufferedReceipt = nil
        if let waiter = pendingWaiter {
            pendingWaiter = nil
            waiter.continuation.resume(returning: nil)
        }
        let waiters = queueWaiters
        queueWaiters.removeAll()
        for w in waiters { w.resume() }
        isDispatching = false
    }

    public func dispatch(frame: ProjectionFrame) async throws -> Receipt {
        if frame.commandId == .firmwareUpdate {
            throw ControlPointError.firmwareUpdateBlocked
        }
        let payload = try frame.encode()
        return try await dispatchEncoded(commandId: frame.commandId, requestId: frame.requestId, payload: payload)
    }

    private func dispatchEncoded(commandId: CommandId, requestId: Int, payload: Data) async throws -> Receipt {
        while isDispatching {
            await withCheckedContinuation { continuation in
                queueWaiters.append(continuation)
            }
        }
        isDispatching = true
        expectedRequest = (commandId, requestId)
        bufferedReceipt = nil
        var timeoutTask: Task<Void, Never>?

        defer {
            timeoutTask?.cancel()
            expectedRequest = nil
            bufferedReceipt = nil
            isDispatching = false
            if !queueWaiters.isEmpty {
                queueWaiters.removeFirst().resume()
            }
        }

        guard let transport else {
            throw ControlPointError.notStarted
        }

        try await transport.writeCharacteristic(
            serviceUuid: SabGattUuids.serviceDataComm,
            characteristicUuid: SabGattUuids.charDataCommControlPoint,
            payload: payload,
            withResponse: false
        )

        let receipt: Receipt?
        if let early = bufferedReceipt {
            bufferedReceipt = nil
            receipt = early
        } else {
            let timeoutNs = UInt64(receiptTimeoutSeconds * 1_000_000_000)
            timeoutTask = Task { [weak self] in
                try? await Task.sleep(nanoseconds: timeoutNs)
                await self?.timeoutWaiter(commandId: commandId, requestId: requestId)
            }
            receipt = await withCheckedContinuation { continuation in
                self.registerWaiter(commandId: commandId, requestId: requestId, continuation: continuation)
            }
        }

        guard let receipt else {
            throw ControlPointError.timeout(commandId: commandId.rawValue, requestId: requestId)
        }
        guard receipt.isSuccess else {
            throw ControlPointError.rejected(status: receipt.status, errorPosition: receipt.errorPosition)
        }
        return receipt
    }

    private func registerWaiter(commandId: CommandId, requestId: Int, continuation: CheckedContinuation<Receipt?, Never>) {
        if let early = bufferedReceipt, early.commandId == commandId, early.requestId == requestId {
            bufferedReceipt = nil
            continuation.resume(returning: early)
            return
        }
        pendingWaiter = (commandId, requestId, continuation)
    }

    private func timeoutWaiter(commandId: CommandId, requestId: Int) {
        if let waiter = pendingWaiter, waiter.commandId == commandId, waiter.requestId == requestId {
            pendingWaiter = nil
            waiter.continuation.resume(returning: nil)
        }
    }

    private func handleReceipt(_ receipt: Receipt) {
        if let waiter = pendingWaiter, waiter.commandId == receipt.commandId, waiter.requestId == receipt.requestId {
            pendingWaiter = nil
            waiter.continuation.resume(returning: receipt)
        } else if let expected = expectedRequest, expected.commandId == receipt.commandId, expected.requestId == receipt.requestId {
            bufferedReceipt = receipt
        }
    }
}
