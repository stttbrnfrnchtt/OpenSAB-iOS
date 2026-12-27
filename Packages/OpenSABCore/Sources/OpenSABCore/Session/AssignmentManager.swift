import Foundation

public final class AssignmentManager {
    private let resultTimeoutSeconds: TimeInterval

    public init(resultTimeoutSeconds: TimeInterval = 0.3) {
        self.resultTimeoutSeconds = resultTimeoutSeconds
    }

    public func executeAssignment(
        transport: GattTransport,
        colorRegistrationNeeded: Bool = true
    ) async throws -> AssignmentReport {
        let sequence = AssignmentBuilder.buildStandardSequence(colorRegistrationNeeded: colorRegistrationNeeded)
        let stream = try? await transport.subscribeNotifications(
            serviceUuid: SabGattUuids.serviceAssignment,
            characteristicUuid: SabGattUuids.charAssignmentControl
        )

        let cache = AssignmentResultCache()
        let readerTask = stream.map { notificationStream in
            Task {
                for await raw in notificationStream {
                    if let parsed = try? AssignmentResultParser.parse(raw) {
                        await cache.store(parsed)
                    }
                }
            }
        }
        defer { readerTask?.cancel() }

        var written = 0
        var accepted = 0
        var rejected: [Int] = []
        var timedOut: [Int] = []

        for record in sequence {
            let payload = record.encode()
            try await transport.writeCharacteristic(
                serviceUuid: SabGattUuids.serviceAssignment,
                characteristicUuid: SabGattUuids.charAssignmentControl,
                payload: payload,
                withResponse: false
            )
            written += 1

            guard let reqId = record.requestId?.intValue else { continue }
            guard readerTask != nil else {
                timedOut.append(reqId)
                continue
            }

            if let result = await cache.waitForResult(requestId: reqId, timeoutSeconds: resultTimeoutSeconds) {
                if result.status.isAccepted {
                    accepted += 1
                } else {
                    rejected.append(reqId)
                }
            } else {
                timedOut.append(reqId)
            }
        }

        try await transport.writeCharacteristic(
            serviceUuid: SabGattUuids.serviceAssignment,
            characteristicUuid: SabGattUuids.charAssignmentControl,
            payload: AssignmentRecord.endAssignment.encode(),
            withResponse: false
        )

        return AssignmentReport(written: written, accepted: accepted, rejected: rejected, timedOut: timedOut)
    }
}

private actor AssignmentResultCache {
    private var results: [Int: AssignmentResult] = [:]
    private var waiters: [Int: CheckedContinuation<AssignmentResult?, Never>] = [:]

    func store(_ result: AssignmentResult) {
        if let waiter = waiters.removeValue(forKey: result.requestId) {
            waiter.resume(returning: result)
        } else {
            results[result.requestId] = result
        }
    }

    func waitForResult(requestId: Int, timeoutSeconds: TimeInterval) async -> AssignmentResult? {
        if let existing = results.removeValue(forKey: requestId) {
            return existing
        }

        return await withTaskGroup(of: AssignmentResult?.self) { group in
            group.addTask {
                await withCheckedContinuation { continuation in
                    Task { await self.registerWaiter(requestId: requestId, continuation: continuation) }
                }
            }
            group.addTask {
                try? await Task.sleep(nanoseconds: UInt64(timeoutSeconds * 1_000_000_000))
                await self.cancelWaiter(requestId: requestId)
                return nil
            }
            let first = await group.next() ?? nil
            group.cancelAll()
            return first
        }
    }

    private func registerWaiter(requestId: Int, continuation: CheckedContinuation<AssignmentResult?, Never>) {
        if let existing = results.removeValue(forKey: requestId) {
            continuation.resume(returning: existing)
        } else {
            waiters[requestId] = continuation
        }
    }

    private func cancelWaiter(requestId: Int) {
        if let waiter = waiters.removeValue(forKey: requestId) {
            waiter.resume(returning: nil)
        }
    }
}
