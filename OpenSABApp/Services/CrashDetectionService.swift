import Combine
import CoreMotion
import Foundation

@MainActor
public final class CrashDetectionService: ObservableObject {
    @Published public var isEnabled = false {
        didSet {
            if isEnabled { startMonitoring() } else { stopMonitoring() }
        }
    }
    @Published public private(set) var sosSecondsRemaining: Int?

    public var onCountdownTick: ((Int) -> Void)?
    public var onSosTriggered: (() -> Void)?

    private let motionManager = CMMotionManager()
    private var countdownTimer: Timer?

    public init() {}

    public func startMonitoring() {
        guard motionManager.isAccelerometerAvailable, !motionManager.isAccelerometerActive else { return }
        motionManager.accelerometerUpdateInterval = 0.05
        motionManager.startAccelerometerUpdates(to: .main) { [weak self] data, _ in
            guard let data else { return }
            let mag = sqrt(pow(data.acceleration.x, 2) + pow(data.acceleration.y, 2) + pow(data.acceleration.z, 2))
            if mag > 4.5 {
                Task { @MainActor in
                    self?.beginCountdown()
                }
            }
        }
    }

    public func stopMonitoring() {
        motionManager.stopAccelerometerUpdates()
        cancelCountdown()
    }

    public func beginCountdown(seconds: Int = 30) {
        guard sosSecondsRemaining == nil else { return }
        sosSecondsRemaining = seconds
        onCountdownTick?(seconds)
        countdownTimer?.invalidate()
        countdownTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self, let current = self.sosSecondsRemaining else { return }
                if current <= 1 {
                    self.cancelCountdown()
                    self.onSosTriggered?()
                } else {
                    self.sosSecondsRemaining = current - 1
                    self.onCountdownTick?(current - 1)
                }
            }
        }
    }

    public func cancelCountdown() {
        countdownTimer?.invalidate()
        countdownTimer = nil
        sosSecondsRemaining = nil
    }
}
