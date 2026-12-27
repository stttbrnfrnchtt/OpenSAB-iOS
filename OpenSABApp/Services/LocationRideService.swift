import Combine
import CoreLocation
import Foundation
import OpenSABCore

@MainActor
public final class LocationRideService: NSObject, ObservableObject {
    @Published public private(set) var currentLocation: CLLocation?
    @Published public private(set) var isRecording = false
    @Published public private(set) var liveDistanceKm: Double = 0
    @Published public private(set) var liveDurationSeconds: TimeInterval = 0
    @Published public private(set) var savedRides: [RideRecord] = []

    public var onLocationUpdate: ((CLLocation) -> Void)?

    private let manager = CLLocationManager()
    private let recorder = RideRecorder()
    private var timer: Timer?

    private var ridesFileUrl: URL {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        return docs.appendingPathComponent("opensab_rides.json")
    }

    public override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBestForNavigation
        manager.allowsBackgroundLocationUpdates = true
        manager.pausesLocationUpdatesAutomatically = false
        loadRides()
    }

    public func requestAuthorization() {
        manager.requestWhenInUseAuthorization()
        manager.startUpdatingLocation()
    }

    public func startRecording() {
        guard !isRecording else { return }
        recorder.start()
        isRecording = true
        liveDistanceKm = 0
        liveDurationSeconds = 0
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self, let start = self.recorder.startedAt else { return }
                self.liveDurationSeconds = Date().timeIntervalSince(start)
            }
        }
    }

    public func stopRecording() {
        timer?.invalidate()
        timer = nil
        if let ride = recorder.stop() {
            savedRides.insert(ride, at: 0)
            saveRides()
        }
        isRecording = false
    }

    private func loadRides() {
        guard let data = try? Data(contentsOf: ridesFileUrl),
              let decoded = try? JSONDecoder().decode([RideRecord].self, from: data) else { return }
        savedRides = decoded
    }

    private func saveRides() {
        if let data = try? JSONEncoder().encode(savedRides) {
            try? data.write(to: ridesFileUrl, options: .atomic)
        }
    }
}

extension LocationRideService: CLLocationManagerDelegate {
    public nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let latest = locations.last else { return }
        Task { @MainActor in
            self.currentLocation = latest
            if self.isRecording {
                self.recorder.record(point: RidePoint(
                    latitude: latest.coordinate.latitude,
                    longitude: latest.coordinate.longitude,
                    altitudeMeters: latest.altitude,
                    speedMps: max(0, latest.speed),
                    timestamp: latest.timestamp
                ))
                self.liveDistanceKm = self.recorder.distanceMeters / 1000.0
            }
            self.onLocationUpdate?(latest)
        }
    }
}
