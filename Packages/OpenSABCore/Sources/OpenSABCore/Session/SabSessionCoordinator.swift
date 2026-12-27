import Foundation

public enum ConnectionStep: String, Equatable, Sendable {
    case idle
    case establishingSecurity = "Security Handshake"
    case readingVehicleIdentity = "Reading Scooter Identity"
    case armingChannels = "Arming GATT Channels"
    case runningAssignment = "Registering Controls & Palette"
    case requestingSabMode = "Requesting SAB Mode"
    case connected = "Connected"
    case failed = "Failed"
}

public struct SabSessionState: Equatable, Sendable {
    public let step: ConnectionStep
    public let vehicle: KnownVehicle?
    public let securitySession: SecuritySession?
    public let dashboardMode: DashboardMode
    public let assignmentReport: AssignmentReport?
    public let errorMessage: String?

    public init(
        step: ConnectionStep = .idle,
        vehicle: KnownVehicle? = nil,
        securitySession: SecuritySession? = nil,
        dashboardMode: DashboardMode = .huMode,
        assignmentReport: AssignmentReport? = nil,
        errorMessage: String? = nil
    ) {
        self.step = step
        self.vehicle = vehicle
        self.securitySession = securitySession
        self.dashboardMode = dashboardMode
        self.assignmentReport = assignmentReport
        self.errorMessage = errorMessage
    }
}

/// Orchestrates the complete Honda SAB BLE connection pipeline, input listener, and keepalive.
public final class SabSessionCoordinator: @unchecked Sendable {
    private let securityManager: SecuritySessionManager
    private let vehicleReader: VehicleInfoReader
    private let assignmentManager: AssignmentManager
    private let controlPointGateway: ControlPointGateway
    private let requestIdGenerator: RequestIdGenerator
    private let framePolicy: VehicleFramePolicy

    private var transport: GattTransport?
    private var inputTask: Task<Void, Never>?
    private var keepaliveTask: Task<Void, Never>?
    private var disconnectTask: Task<Void, Never>?
    private var capabilities = VehicleCapabilities(clusterDisplay: .color)
    private var currentIndicatorsMask: UInt8 = 0
    private var dashboardMode: DashboardMode = .huMode

    public var onStateChange: (@Sendable (SabSessionState) -> Void)?
    public var onHandlebarEvent: (@Sendable (HandlebarEvent) -> Void)?
    public var onLog: (@Sendable (String) -> Void)?
    public var onUnexpectedDisconnect: (@Sendable () -> Void)?

    public init(
        keyStore: SessionKeyStore,
        framePolicy: VehicleFramePolicy = VehicleFramePolicy(),
        assignmentTimeoutSeconds: TimeInterval = 0.3,
        receiptTimeoutSeconds: TimeInterval = 2.0
    ) {
        self.securityManager = SecuritySessionManager(keyStore: keyStore)
        self.vehicleReader = VehicleInfoReader()
        self.assignmentManager = AssignmentManager(resultTimeoutSeconds: assignmentTimeoutSeconds)
        self.controlPointGateway = ControlPointGateway(receiptTimeoutSeconds: receiptTimeoutSeconds)
        self.requestIdGenerator = RequestIdGenerator()
        self.framePolicy = framePolicy
    }

    public func nextRequestId() -> Int {
        requestIdGenerator.nextId()
    }

    public func connect(
        transport: GattTransport,
        customName: String? = nil,
        clusterDisplay: ClusterDisplay = .color,
        sabModeRetryCount: Int = 3,
        keepaliveIntervalSeconds: TimeInterval = 5.0
    ) async throws -> SabSessionState {
        await disconnect()
        self.transport = transport
        self.capabilities = VehicleCapabilities(clusterDisplay: clusterDisplay)
        self.dashboardMode = .huMode
        self.requestIdGenerator.reset()

        var state = SabSessionState(step: .establishingSecurity)
        onStateChange?(state)
        onLog?("Starting RSA-1024 / AES-128 security handshake...")

        do {
            let securitySession = try await securityManager.establishSession(
                deviceId: transport.deviceId,
                transport: transport
            )
            onLog?("Security validated (incrementId=\(securitySession.incrementId))")

            state = SabSessionState(step: .readingVehicleIdentity, securitySession: securitySession)
            onStateChange?(state)
            let vehicle = try await vehicleReader.readVehicleIdentity(
                deviceId: transport.deviceId,
                transport: transport,
                customName: customName,
                clusterDisplay: clusterDisplay
            )
            onLog?("Vehicle: \(vehicle.displayName) (series \(vehicle.vehicleInfo.seriesCode), \(vehicle.vehicleInfo.destinationId.regionCode))")

            state = SabSessionState(step: .armingChannels, vehicle: vehicle, securitySession: securitySession)
            onStateChange?(state)
            try await controlPointGateway.start(transport: transport)

            let inputStream = try await transport.subscribeNotifications(
                serviceUuid: SabGattUuids.serviceDataComm,
                characteristicUuid: SabGattUuids.charFunctionNotification
            )
            inputTask = Task { [weak self] in
                for await raw in inputStream {
                    guard let self else { break }
                    if let event = FunctionNotificationParser.parse(raw) {
                        if case .modeChanged(let mode, _) = event {
                            self.dashboardMode = mode
                        }
                        self.onHandlebarEvent?(event)
                    }
                }
            }

            state = SabSessionState(step: .runningAssignment, vehicle: vehicle, securitySession: securitySession)
            onStateChange?(state)
            let report = try await assignmentManager.executeAssignment(transport: transport, colorRegistrationNeeded: true)
            onLog?("Assignment complete: \(report.accepted)/\(report.written) accepted")

            state = SabSessionState(
                step: .requestingSabMode,
                vehicle: vehicle,
                securitySession: securitySession,
                dashboardMode: dashboardMode,
                assignmentReport: report
            )
            onStateChange?(state)

            for attempt in 0..<max(1, sabModeRetryCount) {
                if dashboardMode == .sabMode { break }
                _ = try? await controlPointGateway.dispatch(
                    frame: .requestSabMode(requestId: requestIdGenerator.nextId())
                )
                if attempt + 1 < sabModeRetryCount {
                    try? await Task.sleep(nanoseconds: 250_000_000)
                }
            }

            keepaliveTask = Task { [weak self] in
                let intervalNs = UInt64(max(0.5, keepaliveIntervalSeconds) * 1_000_000_000)
                while !Task.isCancelled {
                    try? await Task.sleep(nanoseconds: intervalNs)
                    guard let self, !Task.isCancelled, self.transport?.isConnected == true else { break }
                    _ = try? await self.controlPointGateway.dispatch(
                        frame: .activeIndicators(requestId: self.requestIdGenerator.nextId(), indicatorMask: self.currentIndicatorsMask)
                    )
                }
            }

            let connStream = transport.connectionStateStream
            disconnectTask = Task { [weak self] in
                for await connState in connStream {
                    if connState == .disconnected {
                        self?.onUnexpectedDisconnect?()
                        break
                    }
                }
            }

            let finalState = SabSessionState(
                step: .connected,
                vehicle: vehicle,
                securitySession: securitySession,
                dashboardMode: dashboardMode,
                assignmentReport: report
            )
            onStateChange?(finalState)
            return finalState
        } catch {
            await disconnect()
            let failed = SabSessionState(step: .failed, errorMessage: error.localizedDescription)
            onStateChange?(failed)
            onLog?("Connection failed: \(error.localizedDescription)")
            throw error
        }
    }

    public func updateCapabilities(_ display: ClusterDisplay) {
        self.capabilities = VehicleCapabilities(clusterDisplay: display)
    }

    public func sendFrame(_ frame: ProjectionFrame) async throws -> Receipt {
        let adapted = framePolicy.adapt(frame, capabilities: capabilities)
        return try await controlPointGateway.dispatch(frame: adapted)
    }

    public func setActiveIndicators(_ indicators: [ActiveIndicator]) async throws {
        currentIndicatorsMask = ActiveIndicator.mask(of: indicators)
        _ = try await controlPointGateway.dispatch(
            frame: .activeIndicators(requestId: requestIdGenerator.nextId(), indicatorMask: currentIndicatorsMask)
        )
    }

    public func requestSabMode() async throws -> Receipt {
        try await controlPointGateway.dispatch(frame: .requestSabMode(requestId: requestIdGenerator.nextId()))
    }

    public func disconnect() async {
        keepaliveTask?.cancel()
        keepaliveTask = nil
        inputTask?.cancel()
        inputTask = nil
        disconnectTask?.cancel()
        disconnectTask = nil
        await controlPointGateway.stop()
        if let transport {
            await transport.disconnect()
        }
        self.transport = nil
    }
}
