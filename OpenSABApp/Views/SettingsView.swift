import OpenSABCore
import SwiftUI

struct SettingsView: View {
    @ObservedObject var app: AppCoordinator

    var body: some View {
        NavigationStack {
            Form {
                Section("Honda Cluster Display") {
                    Picker("Display Type", selection: $app.clusterDisplay) {
                        Text("Color TFT").tag(ClusterDisplay.color)
                        Text("Monochrome / Segment LCD").tag(ClusterDisplay.monochrome)
                    }
                }

                Section("Audio & Safety") {
                    Toggle("Helmet Voice Cues (TTS)", isOn: $app.helmetSpeechEnabled)
                    Toggle("Auto-Reconnect", isOn: $app.autoReconnect)
                    Toggle("Crash Detection SOS", isOn: $app.crashService.isEnabled)
                    TextField("Emergency Phone Number", text: $app.emergencyPhoneNumber)
                        .keyboardType(.phonePad)
                }

                if let vehicle = app.sessionState.vehicle {
                    Section("Connected Scooter") {
                        LabeledContent("Model / Series", value: vehicle.vehicleInfo.seriesCode)
                        LabeledContent("Market", value: vehicle.vehicleInfo.destinationId.regionCode)
                        LabeledContent("Firmware", value: vehicle.firmwareVersion?.versionString ?? "Unknown")
                    }
                }

                Section("Security") {
                    Button("Reset Stored AES Session Key", role: .destructive) {
                        app.resetStoredSessionKey()
                    }
                }
            }
            .navigationTitle("Settings")
        }
    }
}
