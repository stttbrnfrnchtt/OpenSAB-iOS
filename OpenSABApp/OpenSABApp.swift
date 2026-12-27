import CoreLocation
import Foundation
import OpenSABCore
import SwiftUI
import UIKit

@MainActor
public final class AppCoordinator: ObservableObject {
    @Published public var sessionState = SabSessionState()
    @Published public var mirrorState = ClusterMirrorState(
        header: "OpenSAB",
        line1: "Navigation",
        line2: "Route & GPX",
        iconId: .navigation
    )
    @Published public var logs: [String] = []
    @Published public var clusterDisplay: ClusterDisplay = .color {
        didSet {
            UserDefaults.standard.set(clusterDisplay.rawValue, forKey: "clusterDisplay")
            coordinator.updateCapabilities(clusterDisplay)
            Task { await pushCurrentFrame() }
        }
    }
    @Published public var helmetSpeechEnabled: Bool = true {
        didSet {
            UserDefaults.standard.set(helmetSpeechEnabled, forKey: "helmetSpeechEnabled")
            speechService.isEnabled = helmetSpeechEnabled
        }
    }
    @Published public var autoReconnect: Bool = true {
        didSet { UserDefaults.standard.set(autoReconnect, forKey: "autoReconnect") }
    }
    @Published public var crashDetectionEnabled: Bool = false {
        didSet { crashService.isEnabled = crashDetectionEnabled }
    }
    @Published public var emergencyPhoneNumber: String = "" {
        didSet { UserDefaults.standard.set(emergencyPhoneNumber, forKey: "emergencyPhoneNumber") }
    }
    @Published public var garageWebhooks: [GarageWebhook] = [] {
        didSet {
            menuEngine.garageWebhooks = garageWebhooks
            saveWebhooks()
        }
    }
    @Published public var weather: WeatherSnapshot?
    @Published public var isScannerPresented = false

    public let scanner = CoreBluetoothScanner()
    public let navigationEngine = MapKitNavigationEngine()
    public let musicController = AppleMusicController()
    public let locationService = LocationRideService()
    public let crashService = CrashDetectionService()

    private let keyStore = KeychainSessionStore()
    private let coordinator: SabSessionCoordinator
    private let menuEngine = ClusterMenuEngine()
    private let weatherService = WeatherService()
    private let garageService = GarageWebhookService()
    private let speechService = HelmetSpeechService()
    private var lastWeatherFetch: Date?
    private var triggeredProximityIds: Set<UUID> = []

    public init() {
        self.coordinator = SabSessionCoordinator(keyStore: keyStore)
        if let rawDisplay = UserDefaults.standard.string(forKey: "clusterDisplay"),
           let savedDisplay = ClusterDisplay(rawValue: rawDisplay) {
            self.clusterDisplay = savedDisplay
        }
        if UserDefaults.standard.object(forKey: "helmetSpeechEnabled") != nil {
            self.helmetSpeechEnabled = UserDefaults.standard.bool(forKey: "helmetSpeechEnabled")
        }
        if UserDefaults.standard.object(forKey: "autoReconnect") != nil {
            self.autoReconnect = UserDefaults.standard.bool(forKey: "autoReconnect")
        }
        self.emergencyPhoneNumber = UserDefaults.standard.string(forKey: "emergencyPhoneNumber") ?? ""
        self.speechService.isEnabled = helmetSpeechEnabled
        loadWebhooks()
        wireCallbacks()
    }

    private func wireCallbacks() {
        coordinator.onStateChange = { [weak self] state in
            Task { @MainActor in
                self?.sessionState = state
                if state.step == .connected {
                    self?.locationService.startRecording()
                    await self?.pushCurrentFrame()
                }
            }
        }

        coordinator.onLog = { [weak self] line in
            Task { @MainActor in
                self?.appendLog(line)
            }
        }

        coordinator.onHandlebarEvent = { [weak self] event in
            Task { @MainActor in
                await self?.handle(event: event)
            }
        }

        coordinator.onUnexpectedDisconnect = { [weak self] in
            Task { @MainActor in
                self?.appendLog("BLE link disconnected")
                self?.locationService.stopRecording()
                self?.sessionState = SabSessionState(step: .idle)
            }
        }

        locationService.onLocationUpdate = { [weak self] location in
            Task { @MainActor in
                await self?.handleLocationUpdate(location)
            }
        }

        crashService.onCountdownTick = { [weak self] seconds in
            guard let self else { return }
            self.menuEngine.triggerSosCountdown(secondsLeft: seconds)
            Task { await self.pushCurrentFrame() }
        }

        crashService.onSosTriggered = { [weak self] in
            guard let self else { return }
            self.appendLog("SOS triggered!")
            if !self.emergencyPhoneNumber.isEmpty,
               let url = URL(string: "tel://\(self.emergencyPhoneNumber)") {
                UIApplication.shared.open(url)
            }
        }
    }

    public func connect(to device: ScannedDevice) async {
        do {
            appendLog("Connecting to \(device.name)...")
            let transport = try await scanner.connect(deviceId: device.id)
            _ = try await coordinator.connect(
                transport: transport,
                clusterDisplay: clusterDisplay
            )
            UserDefaults.standard.set(device.id, forKey: "lastDeviceId")
        } catch {
            appendLog("Connect error: \(error.localizedDescription)")
        }
    }

    public func disconnect() async {
        locationService.stopRecording()
        await coordinator.disconnect()
        sessionState = SabSessionState(step: .idle)
    }

    public func sendButtonFromMirror(_ fn: FunctionId) async {
        await applyMenuAction(fn)
    }

    public func requestSabMode() async {
        _ = try? await coordinator.requestSabMode()
    }

    public func resetStoredSessionKey() {
        if let id = sessionState.vehicle?.deviceId ?? UserDefaults.standard.string(forKey: "lastDeviceId") {
            keyStore.removeSessionKey(for: id)
            appendLog("Cleared stored AES session key for \(id)")
        }
    }

    public func triggerWebhook(_ hook: GarageWebhook) async {
        do {
            let status = try await garageService.trigger(hook)
            appendLog("Garage '\(hook.name)' HTTP \(status)")
            speechService.speak("\(hook.name) triggered")
        } catch {
            appendLog("Garage '\(hook.name)' failed: \(error.localizedDescription)")
        }
    }

    public func refreshWeather(force: Bool = false) async {
        guard let loc = locationService.currentLocation else { return }
        if !force, let last = lastWeatherFetch, Date().timeIntervalSince(last) < 600 { return }
        lastWeatherFetch = Date()
        if let snapshot = try? await weatherService.fetchCurrentWeather(
            latitude: loc.coordinate.latitude,
            longitude: loc.coordinate.longitude
        ) {
            weather = snapshot
            menuEngine.weatherState = snapshot
            await pushCurrentFrame()
        }
    }

    private func handle(event: HandlebarEvent) async {
        switch event {
        case .buttonPressed(let fn, _, _):
            await applyMenuAction(fn)
        case .modeChanged(let mode, _):
            appendLog("Cluster mode -> \(mode == .sabMode ? "SAB" : "HU")")
            if mode == .sabMode {
                await pushCurrentFrame()
            }
        }
    }

    private func applyMenuAction(_ fn: FunctionId) async {
        menuEngine.navigationState = navigationEngine.guidance
        menuEngine.musicState = musicController.nowPlaying
        menuEngine.weatherState = weather
        menuEngine.currentRideDistanceKm = locationService.liveDistanceKm
        menuEngine.currentRideDurationSeconds = locationService.liveDurationSeconds

        let effects = menuEngine.handle(functionId: fn)
        for effect in effects {
            switch effect {
            case .musicPlayPause: musicController.togglePlayPause()
            case .musicNext: musicController.nextTrack()
            case .musicPrevious: musicController.previousTrack()
            case .triggerGarageWebhook(let id):
                if let hook = garageWebhooks.first(where: { $0.id == id }) {
                    await triggerWebhook(hook)
                }
            case .cancelSosCountdown:
                crashService.cancelCountdown()
            case .speakCue(let text):
                speechService.speak(text)
            }
        }
        await pushCurrentFrame()
    }

    private func handleLocationUpdate(_ location: CLLocation) async {
        navigationEngine.updateLocation(location)
        menuEngine.navigationState = navigationEngine.guidance
        menuEngine.currentRideDistanceKm = locationService.liveDistanceKm
        menuEngine.currentRideDurationSeconds = locationService.liveDurationSeconds

        let coord = GeoCoordinate(latitude: location.coordinate.latitude, longitude: location.coordinate.longitude)
        for hook in garageWebhooks where hook.isWithinProximity(of: coord) && !triggeredProximityIds.contains(hook.id) {
            triggeredProximityIds.insert(hook.id)
            speechService.speak("Near \(hook.name)")
            appendLog("Proximity reached for \(hook.name)")
        }

        await refreshWeather()
        if sessionState.step == .connected && menuEngine.screenMode == .navigationLive {
            await pushCurrentFrame()
        }
    }

    private func pushCurrentFrame() async {
        mirrorState = menuEngine.buildMirrorState()
        guard sessionState.step == .connected else { return }
        let frame = menuEngine.buildFrame(requestId: coordinator.nextRequestId())
        _ = try? await coordinator.sendFrame(frame)
    }

    private func appendLog(_ line: String) {
        let df = DateFormatter()
        df.dateFormat = "HH:mm:ss"
        logs.insert("[\(df.string(from: Date()))] \(line)", at: 0)
        if logs.count > 120 { logs.removeLast() }
    }

    private var webhooksFileUrl: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
            .appendingPathComponent("opensab_webhooks.json")
    }

    private func loadWebhooks() {
        guard let data = try? Data(contentsOf: webhooksFileUrl),
              let decoded = try? JSONDecoder().decode([GarageWebhook].self, from: data) else { return }
        garageWebhooks = decoded
        menuEngine.garageWebhooks = decoded
    }

    private func saveWebhooks() {
        if let data = try? JSONEncoder().encode(garageWebhooks) {
            try? data.write(to: webhooksFileUrl, options: .atomic)
        }
    }
}

@main
struct OpenSABApp: App {
    @StateObject private var app = AppCoordinator()

    var body: some Scene {
        WindowGroup {
            ContentView(app: app)
                .onAppear {
                    app.locationService.requestAuthorization()
                }
        }
    }
}
